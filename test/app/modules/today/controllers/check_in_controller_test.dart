import 'dart:async';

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

  setUp(() {
    service = MockCheckIns();
    pending = MockPending();
    connectivity = ConnectivityState();
    when(() => pending.read()).thenAnswer((_) async => null);
    when(() => pending.save(any(), any())).thenAnswer((_) async {});
    when(() => pending.clear()).thenAnswer((_) async {});
    when(() => service.fetchDay(any())).thenAnswer(
      (_) async => const CheckIn(dayKey: todayKey),
    );
    when(() => service.save(any(), any())).thenAnswer((_) async {});
  });

  CheckInController controller({DateTime? now}) => CheckInController(
    service: service,
    connectivity: connectivity,
    pending: pending,
    now: () => now ?? fixedNow(),
  );

  Future<CheckInController> loaded({
    DateTime? now,
    CheckIn? answer,
  }) async {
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
      answer: CheckIn(
        dayKey: todayKey,
        score: 4,
        answeredAt: istAt(6, 55),
      ),
      now: istAt(7, 0),
    );
    expect(checkIn.phase, CheckInPhase.answered);
    expect(checkIn.phase, isNot(CheckInPhase.doneAndDimmed));
  });

  test('an answer 90 minutes old dims to the compact row', () async {
    final checkIn = await loaded(
      answer: CheckIn(
        dayKey: todayKey,
        score: 4,
        answeredAt: istAt(6, 55),
      ),
      now: istAt(7, 20),
    );
    expect(checkIn.phase, CheckInPhase.answered);

    final dimmed = await loaded(
      answer: CheckIn(
        dayKey: todayKey,
        score: 4,
        answeredAt: istAt(6, 55),
      ),
      now: istAt(8, 30),
    );
    expect(dimmed.phase, CheckInPhase.doneAndDimmed);
  });

  test('Edit opens the scale and Cancel leaves it', () async {
    final checkIn = await loaded(
      answer: CheckIn(
        dayKey: todayKey,
        score: 4,
        answeredAt: istAt(6, 55),
      ),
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
    await Future<void>.delayed(Duration.zero);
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
    await Future<void>.delayed(Duration.zero);
    expect(checkIn.phase, CheckInPhase.saveFailed);
    expect(checkIn.score, 4);

    fail = false;
    checkIn.retry();
    await Future<void>.delayed(Duration.zero);
    expect(checkIn.phase, CheckInPhase.answered);
    verify(() => service.save(todayKey, 4)).called(2);
  });

  test('an answer made offline waits on the phone and sends online', () async {
    ({String dayKey, int score})? stored;
    when(() => pending.save(any(), any())).thenAnswer((invocation) async {
      stored = (
        dayKey: invocation.positionalArguments[0] as String,
        score: invocation.positionalArguments[1] as int,
      );
    });
    when(() => pending.clear()).thenAnswer((_) async => stored = null);
    when(() => pending.read()).thenAnswer((_) async => stored);
    connectivity.offline.value = true;
    final checkIn = controller(now: istAt(6, 55));
    checkIn.onInit();
    await checkIn.load();

    checkIn.answer(4);
    await Future<void>.delayed(Duration.zero);
    expect(checkIn.phase, CheckInPhase.offlineQueued);
    verify(() => pending.save(todayKey, 4)).called(1);
    verifyNever(() => service.save(any(), any()));

    connectivity.offline.value = false;
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(checkIn.phase, CheckInPhase.answered);
    verify(() => service.save(todayKey, 4)).called(1);
    verify(() => pending.clear()).called(greaterThanOrEqualTo(1));
  });

  test('a pending answer for today loads as queued', () async {
    when(
      () => pending.read(),
    ).thenAnswer((_) async => (dayKey: todayKey, score: 5));
    connectivity.offline.value = true;
    final checkIn = controller();
    await checkIn.load();
    expect(checkIn.phase, CheckInPhase.offlineQueued);
    expect(checkIn.score, 5);
  });

  test('a pending answer for another day is ignored', () async {
    when(
      () => pending.read(),
    ).thenAnswer((_) async => (dayKey: yesterdayKey, score: 5));
    final checkIn = await loaded();
    expect(checkIn.phase, CheckInPhase.howDoYouFeel);
    expect(checkIn.score, isNull);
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
    await Future<void>.delayed(Duration.zero);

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
    when(
      () => pending.read(),
    ).thenAnswer((_) async => (dayKey: todayKey, score: 4));
    final checkIn = await loaded(
      answer: CheckIn(
        dayKey: todayKey,
        score: 4,
        answeredAt: istAt(6, 55),
      ),
      now: istAt(7, 0),
    );
    expect(checkIn.phase, CheckInPhase.answered);
    expect(checkIn.queued.value, isFalse);
    verify(() => pending.clear()).called(1);
  });
}
