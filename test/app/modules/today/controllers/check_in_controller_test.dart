import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/check_in.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/check_ins_service.dart';
import 'package:heliolytics/app/data/services/storage/check_in_pending_storage.dart';
import 'package:heliolytics/app/modules/today/controllers/check_in_controller.dart';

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

  /// The answer the phone keeps, as the storage would.
  ({String dayKey, int score})? stored;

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
    stored = null;
    when(() => pending.read()).thenAnswer((_) async => stored);
    when(() => pending.save(any(), any())).thenAnswer((invocation) async {
      stored = (
        dayKey: invocation.positionalArguments[0] as String,
        score: invocation.positionalArguments[1] as int,
      );
    });
    when(() => pending.clear()).thenAnswer((_) async => stored = null);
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

  test('a stored answer draws Saved with Edit', () async {
    final checkIn = await loaded(
      answer: CheckIn(dayKey: todayKey, score: 4, answeredAt: istAt(6, 55)),
      now: istAt(7, 0),
    );
    expect(checkIn.phase, CheckInPhase.answered);
    expect(checkIn.phase, isNot(CheckInPhase.doneAndDimmed));
  });

  test('an answer 90 minutes old dims to the compact row', () async {
    final checkIn = await loaded(
      answer: CheckIn(dayKey: todayKey, score: 4, answeredAt: istAt(6, 55)),
      now: istAt(7, 20),
    );
    expect(checkIn.phase, CheckInPhase.answered);

    final dimmed = await loaded(
      answer: CheckIn(dayKey: todayKey, score: 4, answeredAt: istAt(6, 55)),
      now: istAt(8, 30),
    );
    expect(dimmed.phase, CheckInPhase.doneAndDimmed);
  });

  test('Edit opens the scale and Cancel leaves it', () async {
    final checkIn = await loaded(
      answer: CheckIn(dayKey: todayKey, score: 4, answeredAt: istAt(6, 55)),
      now: istAt(7, 10),
    );
    checkIn.beginEdit();
    expect(checkIn.phase, CheckInPhase.editAnswer);
    expect(checkIn.score, 4);

    checkIn.cancelEdit();
    expect(checkIn.phase, CheckInPhase.answered);
  });

  test('an answer saves through Saving to Saved', () async {
    final completer = Completer<void>();
    when(() => service.save(any(), any())).thenAnswer((_) => completer.future);
    final checkIn = await loaded(now: istAt(6, 52));

    checkIn.answer(4);
    expect(checkIn.phase, CheckInPhase.saving);
    expect(checkIn.score, 4);

    completer.complete();
    await pumpEventQueue();
    expect(checkIn.phase, CheckInPhase.answered);
    verify(() => service.save(todayKey, 4)).called(1);
  });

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
    verify(() => pending.save(todayKey, 4)).called(1);
    verifyNever(() => service.save(any(), any()));

    // The cached-GET flag flips back with the next reply from the server.
    link = [ConnectivityResult.wifi];
    connectivity.offline.value = true;
    connectivity.offline.value = false;
    await pumpEventQueue();
    await pumpEventQueue();
    expect(checkIn.phase, CheckInPhase.answered);
    verify(() => service.save(todayKey, 4)).called(1);
    expect(stored, isNull);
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
      expect(stored, (dayKey: todayKey, score: 4));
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
        expect(stored, (dayKey: todayKey, score: 3));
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
        expect(stored, (dayKey: todayKey, score: 5));
        verifyNever(() => service.save(any(), any()));
      },
    );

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
      expect(stored, isNull);
    });
  });

  group('a kept answer', () {
    test('a pending answer for today loads as queued while offline', () async {
      stored = (dayKey: todayKey, score: 5);
      link = [ConnectivityResult.none];
      final checkIn = controller();
      await checkIn.load();
      expect(checkIn.phase, CheckInPhase.offlineQueued);
      expect(checkIn.score, 5);
      expect(stored, (dayKey: todayKey, score: 5));
      verifyNever(() => service.save(any(), any()));
    });

    test('is sent on the next load', () async {
      stored = (dayKey: todayKey, score: 5);
      final checkIn = controller(now: istAt(7, 0));
      await checkIn.load();

      verify(() => service.save(todayKey, 5)).called(1);
      expect(checkIn.phase, CheckInPhase.answered);
      expect(stored, isNull);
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
      expect(stored, isNull);
      checkIn.onClose();
    });

    test('a loss of the link announced as none sends nothing', () async {
      stored = (dayKey: todayKey, score: 4);
      link = [ConnectivityResult.none];
      final checkIn = controller(now: istAt(6, 55));
      checkIn.onInit();
      await pumpEventQueue();
      await pumpEventQueue();
      clearInteractions(service);

      linkChanges.add(const [ConnectivityResult.none]);
      await pumpEventQueue();

      verifyNever(() => service.save(any(), any()));
      expect(stored, (dayKey: todayKey, score: 4));
      checkIn.onClose();
    });

    test('from an earlier day is sent for that day after a restart', () async {
      stored = (dayKey: yesterdayKey, score: 5);
      final checkIn = await loaded(now: istAt(7, 0));

      verify(() => service.save(yesterdayKey, 5)).called(1);
      verifyNever(() => service.save(todayKey, any()));
      expect(stored, isNull);
      expect(checkIn.phase, CheckInPhase.howDoYouFeel);
      expect(checkIn.score, isNull);
    });

    test('from an earlier day stays until the server answers', () async {
      stored = (dayKey: yesterdayKey, score: 5);
      when(() => service.save(any(), any())).thenAnswer(
        (_) async => throw DioException.connectionError(
          requestOptions: RequestOptions(path: '/api/check-ins/$yesterdayKey'),
          reason: 'no route',
        ),
      );
      await loaded(now: istAt(7, 0));
      expect(stored, (dayKey: yesterdayKey, score: 5));

      when(() => service.save(any(), any())).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/check-ins/2026-11-29',
          statusCode: 500,
        ),
      );
      await loaded(now: istAt(7, 0));
      expect(stored, (dayKey: yesterdayKey, score: 5));

      when(() => service.save(any(), any())).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.clientError,
          path: '/api/check-ins/2026-11-29',
          statusCode: 422,
        ),
      );
      await loaded(now: istAt(7, 0));
      expect(stored, isNull);
    });

    test('from an earlier day is not dropped by today answer', () async {
      stored = (dayKey: yesterdayKey, score: 5);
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
      expect(stored, (dayKey: yesterdayKey, score: 5));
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
    stored = (dayKey: todayKey, score: 4);
    final checkIn = await loaded(
      answer: CheckIn(dayKey: todayKey, score: 4, answeredAt: istAt(6, 55)),
      now: istAt(7, 0),
    );
    expect(checkIn.phase, CheckInPhase.answered);
    expect(checkIn.queued.value, isFalse);
    expect(stored, isNull);
    verifyNever(() => service.save(any(), any()));
  });
}
