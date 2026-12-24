import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/check_in.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/check_ins_service.dart';
import 'package:heliolytics/data/services/storage/check_in_pending_storage.dart';
import 'package:heliolytics/modules/today/controllers/check_in_controller.dart';

import '../today_test_support.dart';

class MockCheckIns extends Mock implements CheckInsService {}

class MockPending extends Mock implements CheckInPendingStorage {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockCheckIns service;
  late MockPending pending;
  late ConnectivityState connectivity;

  /// What `connectivity_plus` reports now, and the changes it announces.
  late List<ConnectivityResult> link;
  late StreamController<List<ConnectivityResult>> linkChanges;

  /// The answers the phone keeps, as the storage would.
  late Map<String, int> stored;

  setUp(() {
    service = MockCheckIns();
    pending = MockPending();
    link = [ConnectivityResult.wifi];
    linkChanges = StreamController<List<ConnectivityResult>>.broadcast();
    addTearDown(linkChanges.close);
    connectivity = ConnectivityState(
      check: () async => link,
      changes: linkChanges.stream,
    );
    stored = {};
    when(() => pending.read()).thenAnswer((_) async => Map.of(stored));
    when(() => pending.save(any(), any())).thenAnswer((invocation) async {
      stored[invocation.positionalArguments[0] as String] =
          invocation.positionalArguments[1] as int;
    });
    when(() => pending.clear(any())).thenAnswer((invocation) async {
      stored.remove(invocation.positionalArguments[0] as String);
    });
    when(
      () => service.fetchDay(any()),
    ).thenAnswer((_) async => const CheckIn(dayKey: todayKey));
    when(() => service.save(any(), any())).thenAnswer((_) async {});
  });

  CheckInController controller({DateTime? now}) => CheckInController(
    service: service,
    connectivity: connectivity,
    pending: pending,
    now: () => now ?? fixedNow(),
  );

  Future<CheckInController> loaded({DateTime? now, CheckIn? answer}) async {
    if (answer != null) {
      when(() => service.fetchDay(any())).thenAnswer((_) async => answer);
    }
    final checkIn = controller(now: now);
    await checkIn.load();
    return checkIn;
  }

  test('no answer draws the scale', () async {
    final checkIn = await loaded();
    expect(checkIn.phase, CheckInPhase.howDoYouFeel);
    expect(checkIn.score, isNull);
  });

  test('a stored answer draws Saved with the full scale', () async {
    final checkIn = await loaded(
      answer: CheckIn(dayKey: todayKey, score: 4, answeredAt: istAt(6, 55)),
      now: istAt(7, 0),
    );
    expect(checkIn.phase, CheckInPhase.answered);
    expect(checkIn.score, 4);
  });

  test('an old answer still draws the full scale', () async {
    final checkIn = await loaded(
      answer: CheckIn(dayKey: todayKey, score: 4, answeredAt: istAt(6, 55)),
      now: istAt(8, 30),
    );
    expect(checkIn.phase, CheckInPhase.answered);
    expect(checkIn.score, 4);
  });

  test('tapping a new score writes it with no extra save step', () async {
    final checkIn = await loaded(
      answer: CheckIn(dayKey: todayKey, score: 4, answeredAt: istAt(6, 55)),
      now: istAt(7, 0),
    );

    checkIn.answer(2);
    expect(checkIn.score, 2);
    await pumpEventQueue();

    expect(checkIn.phase, CheckInPhase.answered);
    expect(checkIn.checkIn.value?.score, 2);
    verify(() => service.save(todayKey, 2)).called(1);
  });

  test('tapping the score already saved writes nothing', () async {
    final checkIn = await loaded(
      answer: CheckIn(dayKey: todayKey, score: 4, answeredAt: istAt(6, 55)),
      now: istAt(7, 0),
    );

    checkIn.answer(4);
    await pumpEventQueue();

    expect(checkIn.score, 4);
    verifyNever(() => service.save(any(), any()));
  });

  group('rapid taps', () {
    test('keep the last choice while the first write is in flight', () async {
      final first = Completer<void>();
      final writes = <int>[];
      when(() => service.save(any(), any())).thenAnswer((invocation) {
        final value = invocation.positionalArguments[1] as int;
        writes.add(value);
        return writes.length == 1 ? first.future : Future.value();
      });
      final checkIn = await loaded(now: istAt(6, 52));

      checkIn.answer(4);
      await pumpEventQueue();
      expect(writes, [4]);

      checkIn.answer(3);
      checkIn.answer(2);
      expect(checkIn.score, 2);

      first.complete();
      await pumpEventQueue();
      await pumpEventQueue();

      expect(writes, [4, 2]);
      expect(checkIn.score, 2);
      expect(checkIn.checkIn.value?.score, 2);
      expect(checkIn.phase, CheckInPhase.answered);
      expect(stored, isEmpty);
    });

    test('a repeated tap while saving writes once', () async {
      final first = Completer<void>();
      var writes = 0;
      when(() => service.save(any(), any())).thenAnswer((_) {
        writes++;
        return first.future;
      });
      final checkIn = await loaded(now: istAt(6, 52));

      checkIn.answer(4);
      await pumpEventQueue();
      checkIn.answer(4);
      await pumpEventQueue();

      expect(writes, 1);
      first.complete();
      await pumpEventQueue();
      expect(checkIn.phase, CheckInPhase.answered);
    });

    test('a stored score tapped back sends the last choice', () async {
      final gates = <Completer<void>>[];
      final writes = <int>[];
      when(() => service.save(any(), any())).thenAnswer((invocation) {
        writes.add(invocation.positionalArguments[1] as int);
        final gate = Completer<void>();
        gates.add(gate);
        return gate.future;
      });
      final checkIn = await loaded(
        answer: CheckIn(dayKey: todayKey, score: 4, answeredAt: istAt(6, 55)),
        now: istAt(7, 0),
      );

      checkIn.answer(3);
      await pumpEventQueue();
      expect(writes, [3]);

      checkIn.answer(4);
      await pumpEventQueue();
      gates[0].complete();
      await pumpEventQueue();
      await pumpEventQueue();

      // The 3 landed, so the next pass must not mistake the old stored 4 for
      // the newest choice.
      expect(writes, [3, 4]);
      expect(checkIn.checkIn.value?.score, 3);

      gates[1].complete();
      await pumpEventQueue();
      await pumpEventQueue();
      expect(checkIn.checkIn.value?.score, 4);
      expect(checkIn.phase, CheckInPhase.answered);
      expect(stored, isEmpty);
    });

    test('1 to 2 to 1 from no answer sends each choice in order', () async {
      final gates = <Completer<void>>[];
      final writes = <int>[];
      when(() => service.save(any(), any())).thenAnswer((invocation) {
        writes.add(invocation.positionalArguments[1] as int);
        final gate = Completer<void>();
        gates.add(gate);
        return gate.future;
      });
      final checkIn = await loaded(now: istAt(6, 52));

      checkIn.answer(1);
      await pumpEventQueue();
      expect(writes, [1]);

      checkIn.answer(2);
      await pumpEventQueue();
      gates[0].complete();
      await pumpEventQueue();
      await pumpEventQueue();
      expect(writes, [1, 2]);

      checkIn.answer(1);
      await pumpEventQueue();
      gates[1].complete();
      await pumpEventQueue();
      await pumpEventQueue();
      expect(writes, [1, 2, 1]);

      gates[2].complete();
      await pumpEventQueue();
      await pumpEventQueue();
      expect(checkIn.checkIn.value?.score, 1);
      expect(checkIn.phase, CheckInPhase.answered);
      expect(stored, isEmpty);
    });

    test('keep the last choice while offline', () async {
      link = [ConnectivityResult.none];
      final checkIn = await loaded(now: istAt(6, 52));

      checkIn.answer(4);
      checkIn.answer(3);
      checkIn.answer(2);
      await pumpEventQueue();
      await pumpEventQueue();

      expect(checkIn.score, 2);
      expect(checkIn.phase, CheckInPhase.offlineQueued);
      expect(stored, {todayKey: 2});
      verifyNever(() => service.save(any(), any()));
    });
  });

  test('a late read does not restore an older score', () async {
    final read = Completer<CheckIn>();
    when(() => service.fetchDay(any())).thenAnswer((_) => read.future);
    final checkIn = controller(now: istAt(6, 52));

    final loading = checkIn.load();
    await pumpEventQueue();
    checkIn.answer(2);
    await pumpEventQueue();
    read.complete(
      CheckIn(dayKey: todayKey, score: 4, answeredAt: istAt(6, 55)),
    );
    await loading;
    await pumpEventQueue();

    expect(checkIn.score, 2);
    expect(checkIn.checkIn.value?.score, 2);
    verify(() => service.save(todayKey, 2)).called(1);
  });

  test(
    'a late read served from the phone does not change the last choice',
    () async {
      final read = Completer<CheckIn>();
      when(() => service.fetchDay(any())).thenAnswer((_) => read.future);
      stored = {todayKey: 2};
      final checkIn = controller(now: istAt(6, 52));

      final loading = checkIn.load();
      await pumpEventQueue();
      expect(checkIn.score, 2);
      read.complete(
        CheckIn(dayKey: todayKey, score: 4, answeredAt: istAt(6, 55)),
      );
      await loading;
      await pumpEventQueue();

      expect(checkIn.score, 2);
    },
  );

  test('a failed save draws Not saved and Retry writes again', () async {
    var fail = true;
    when(() => service.save(any(), any())).thenAnswer((_) async {
      if (fail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/check-ins/2026-11-30',
        );
      }
    });
    final checkIn = await loaded(now: istAt(6, 56));

    checkIn.answer(4);
    await pumpEventQueue();
    expect(checkIn.phase, CheckInPhase.saveFailed);
    expect(checkIn.score, 4);

    fail = false;
    checkIn.retry();
    await pumpEventQueue();
    expect(checkIn.phase, CheckInPhase.answered);
    verify(() => service.save(todayKey, 4)).called(2);
  });

  test('an answer made offline waits on the phone and sends online', () async {
    link = [ConnectivityResult.none];
    final checkIn = controller(now: istAt(6, 55));
    checkIn.onInit();
    await checkIn.load();

    checkIn.answer(4);
    await pumpEventQueue();
    expect(checkIn.phase, CheckInPhase.offlineQueued);
    expect(stored, {todayKey: 4});
    verifyNever(() => service.save(any(), any()));

    // The cached-GET flag flips back with the next reply from the server.
    link = [ConnectivityResult.wifi];
    connectivity.offline.value = true;
    connectivity.offline.value = false;
    await pumpEventQueue();
    await pumpEventQueue();
    expect(checkIn.phase, CheckInPhase.answered);
    verify(() => service.save(todayKey, 4)).called(1);
    expect(stored, isEmpty);
    checkIn.onClose();
  });

  group('an answer with no connection', () {
    test('a connection error keeps it before any GET fell back to the '
        'saved copy', () async {
      when(() => service.save(any(), any())).thenAnswer(
        (_) async => throw DioException.connectionError(
          requestOptions: RequestOptions(path: '/api/check-ins/$todayKey'),
          reason: 'no route',
        ),
      );
      expect(connectivity.offline.value, isFalse);
      final checkIn = await loaded(now: istAt(6, 55));

      checkIn.answer(4);
      await pumpEventQueue();
      await pumpEventQueue();

      expect(checkIn.phase, CheckInPhase.offlineQueued);
      expect(checkIn.queued.value, isTrue);
      expect(checkIn.saveFailed.value, isFalse);
      expect(stored, {todayKey: 4});
    });

    for (final type in [
      DioExceptionType.connectionTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.receiveTimeout,
    ]) {
      test('a ${type.name} keeps it', () async {
        when(() => service.save(any(), any())).thenAnswer(
          (_) async => throw DioException(
            requestOptions: RequestOptions(path: '/api/check-ins/$todayKey'),
            type: type,
          ),
        );
        final checkIn = await loaded(now: istAt(6, 55));

        checkIn.answer(3);
        await pumpEventQueue();
        await pumpEventQueue();

        expect(checkIn.phase, CheckInPhase.offlineQueued);
        expect(stored, {todayKey: 3});
      });
    }

    test(
      'connectivity_plus reporting none keeps it without a request',
      () async {
        link = [ConnectivityResult.none];
        expect(connectivity.offline.value, isFalse);
        final checkIn = await loaded(now: istAt(6, 55));

        checkIn.answer(5);
        await pumpEventQueue();
        await pumpEventQueue();

        expect(checkIn.phase, CheckInPhase.offlineQueued);
        expect(stored, {todayKey: 5});
        verifyNever(() => service.save(any(), any()));
      },
    );

    test('a server failure keeps the choice for the next run', () async {
      when(() => service.save(any(), any())).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/check-ins/2026-11-30',
        ),
      );
      final first = await loaded(now: istAt(6, 55));
      first.answer(4);
      await pumpEventQueue();
      expect(first.phase, CheckInPhase.saveFailed);
      expect(stored, {todayKey: 4});

      // The next run sends the kept choice once the server accepts it.
      when(() => service.save(any(), any())).thenAnswer((_) async {});
      clearInteractions(service);
      final restarted = await loaded(now: istAt(7, 0));
      await pumpEventQueue();
      verify(() => service.save(todayKey, 4)).called(1);
      expect(restarted.phase, CheckInPhase.answered);
      expect(stored, isEmpty);
    });

    test('a server refusal still fails and keeps nothing', () async {
      when(() => service.save(any(), any())).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.clientError,
          path: '/api/check-ins/2026-11-30',
          statusCode: 422,
        ),
      );
      final checkIn = await loaded(now: istAt(6, 55));

      checkIn.answer(4);
      await pumpEventQueue();
      await pumpEventQueue();

      expect(checkIn.phase, CheckInPhase.saveFailed);
      expect(checkIn.queued.value, isFalse);
      expect(stored, isEmpty);
    });
  });

  group('a kept answer', () {
    test('a pending answer for today loads as queued while offline', () async {
      stored = {todayKey: 5};
      link = [ConnectivityResult.none];
      final checkIn = controller();
      await checkIn.load();
      expect(checkIn.phase, CheckInPhase.offlineQueued);
      expect(checkIn.score, 5);
      expect(stored, {todayKey: 5});
      verifyNever(() => service.save(any(), any()));
    });

    test('is sent on the next load', () async {
      stored = {todayKey: 5};
      final checkIn = controller(now: istAt(7, 0));
      await checkIn.load();

      verify(() => service.save(todayKey, 5)).called(1);
      expect(checkIn.phase, CheckInPhase.answered);
      expect(stored, isEmpty);
    });

    test('is sent when the connection returns', () async {
      link = [ConnectivityResult.none];
      final checkIn = controller(now: istAt(6, 55));
      checkIn.onInit();
      await pumpEventQueue();
      checkIn.answer(4);
      await pumpEventQueue();
      await pumpEventQueue();
      expect(checkIn.phase, CheckInPhase.offlineQueued);

      link = [ConnectivityResult.wifi];
      linkChanges.add(link);
      await pumpEventQueue();
      await pumpEventQueue();

      expect(checkIn.phase, CheckInPhase.answered);
      verify(() => service.save(todayKey, 4)).called(1);
      expect(stored, isEmpty);
      checkIn.onClose();
    });

    test('a loss of the link announced as none sends nothing', () async {
      stored = {todayKey: 4};
      link = [ConnectivityResult.none];
      final checkIn = controller(now: istAt(6, 55));
      checkIn.onInit();
      await pumpEventQueue();
      await pumpEventQueue();
      clearInteractions(service);

      linkChanges.add(const [ConnectivityResult.none]);
      await pumpEventQueue();

      verifyNever(() => service.save(any(), any()));
      expect(stored, {todayKey: 4});
      checkIn.onClose();
    });

    test('from an earlier day is sent for that day after a restart', () async {
      stored = {yesterdayKey: 5};
      final checkIn = await loaded(now: istAt(7, 0));

      verify(() => service.save(yesterdayKey, 5)).called(1);
      verifyNever(() => service.save(todayKey, any()));
      expect(stored, isEmpty);
      expect(checkIn.phase, CheckInPhase.howDoYouFeel);
      expect(checkIn.score, isNull);
    });

    test('from an earlier day stays until the server answers', () async {
      stored = {yesterdayKey: 5};
      when(() => service.save(any(), any())).thenAnswer(
        (_) async => throw DioException.connectionError(
          requestOptions: RequestOptions(path: '/api/check-ins/$yesterdayKey'),
          reason: 'no route',
        ),
      );
      await loaded(now: istAt(7, 0));
      expect(stored, {yesterdayKey: 5});

      when(() => service.save(any(), any())).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/check-ins/2026-11-29',
          statusCode: 500,
        ),
      );
      await loaded(now: istAt(7, 0));
      expect(stored, {yesterdayKey: 5});

      when(() => service.save(any(), any())).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.clientError,
          path: '/api/check-ins/2026-11-29',
          statusCode: 422,
        ),
      );
      await loaded(now: istAt(7, 0));
      expect(stored, isEmpty);
    });

    test('from an earlier day is not dropped by a today answer', () async {
      stored = {yesterdayKey: 5};
      when(() => service.save(yesterdayKey, any())).thenAnswer(
        (_) async => throw DioException.connectionError(
          requestOptions: RequestOptions(path: '/api/check-ins/$yesterdayKey'),
          reason: 'no route',
        ),
      );
      final checkIn = await loaded(now: istAt(7, 0));

      // An answer saved for today must not clear what yesterday still owes.
      checkIn.answer(3);
      await pumpEventQueue();
      await pumpEventQueue();

      verify(() => service.save(todayKey, 3)).called(1);
      expect(stored, {yesterdayKey: 5});
    });

    test('survives a restart and sends both days once', () async {
      stored = {yesterdayKey: 5, todayKey: 4};
      link = [ConnectivityResult.none];
      final offline = controller(now: istAt(7, 0));
      await offline.load();
      expect(offline.score, 4);
      expect(offline.phase, CheckInPhase.offlineQueued);
      expect(stored, {yesterdayKey: 5, todayKey: 4});
      verifyNever(() => service.save(any(), any()));

      link = [ConnectivityResult.wifi];
      final restarted = controller(now: istAt(7, 0));
      await restarted.load();
      await pumpEventQueue();
      await pumpEventQueue();

      verify(() => service.save(todayKey, 4)).called(1);
      verify(() => service.save(yesterdayKey, 5)).called(1);
      expect(stored, isEmpty);
      expect(restarted.phase, CheckInPhase.answered);

      // A second restart finds nothing owed and writes nothing.
      when(
        () => service.fetchDay(any()),
      ).thenAnswer((_) async => const CheckIn(dayKey: todayKey, score: 4));
      clearInteractions(service);
      final again = controller(now: istAt(7, 0));
      await again.load();
      verify(() => service.fetchDay(todayKey)).called(1);
      verifyNever(() => service.save(any(), any()));
      expect(again.score, 4);
      expect(again.phase, CheckInPhase.answered);
    });
  });

  test('a failed read draws the load-failed state', () async {
    when(() => service.fetchDay(any())).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/check-ins',
      ),
    );
    final checkIn = await loaded();

    expect(checkIn.phase, CheckInPhase.loadFailed);
    expect(checkIn.loadFailed.value, isTrue);
  });

  test('Retry after a failed read reads again and draws the scale', () async {
    var fail = true;
    when(() => service.fetchDay(any())).thenAnswer((_) async {
      if (fail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/check-ins',
        );
      }
      return const CheckIn(dayKey: todayKey);
    });
    final checkIn = await loaded();
    expect(checkIn.phase, CheckInPhase.loadFailed);

    fail = false;
    checkIn.retryLoad();
    await pumpEventQueue();

    expect(checkIn.phase, CheckInPhase.howDoYouFeel);
    verify(() => service.fetchDay(todayKey)).called(2);
  });

  test('an unserved check-in route is not a failed read', () async {
    when(() => service.fetchDay(any())).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.notFound,
        path: '/api/check-ins',
      ),
    );
    final checkIn = await loaded();

    expect(checkIn.phase, CheckInPhase.howDoYouFeel);
    expect(checkIn.loadFailed.value, isFalse);
  });

  test('a pending answer the server already has is dropped', () async {
    stored = {todayKey: 4};
    final checkIn = await loaded(
      answer: CheckIn(dayKey: todayKey, score: 4, answeredAt: istAt(6, 55)),
      now: istAt(7, 0),
    );
    expect(checkIn.phase, CheckInPhase.answered);
    expect(checkIn.queued.value, isFalse);
    expect(stored, isEmpty);
    verifyNever(() => service.save(any(), any()));
  });

  test('after midnight the card asks and writes for the new day', () async {
    when(() => service.fetchDay(todayKey)).thenAnswer(
      (_) async =>
          CheckIn(dayKey: todayKey, score: 4, answeredAt: istAt(6, 55)),
    );
    when(
      () => service.fetchDay('2026-12-01'),
    ).thenAnswer((_) async => const CheckIn(dayKey: '2026-12-01'));
    final today = todayKey.obs;
    final checkIn = CheckInController(
      service: service,
      connectivity: connectivity,
      pending: pending,
      today: today,
      now: () => fixedNow(),
    )..onInit();
    addTearDown(checkIn.onClose);
    await pumpEventQueue();
    expect(checkIn.score, 4);

    today.value = '2026-12-01';
    await pumpEventQueue();
    expect(checkIn.phase, CheckInPhase.howDoYouFeel);
    checkIn.answer(2);
    await pumpEventQueue();

    verify(() => service.save('2026-12-01', 2)).called(1);
  });
}
