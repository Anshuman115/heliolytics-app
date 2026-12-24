import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/data/models/morning_summary.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/modules/sleep_plan/controllers/morning_summary_controller.dart';

import '../sleep_plan_test_support.dart';

void main() {
  late MockSleepService sleep;
  late MockNotesService notes;
  late StreamController<String> changes;

  setUp(() {
    sleep = MockSleepService();
    notes = MockNotesService();
    changes = StreamController<String>.broadcast();
    addTearDown(changes.close);
    when(() => sleep.changes).thenAnswer((_) => changes.stream);
    when(
      () => sleep.fetchMorningSummary(any()),
    ).thenAnswer((_) async => morningSummaryFixture());
    when(
      () => sleep.fetchPlan(),
    ).thenAnswer((_) async => planFixture(nights: planNights()));
    when(() => notes.fetchDay(any())).thenAnswer((_) async => notesFixture());
  });

  MorningSummaryController controller({String day = sleepToday}) =>
      MorningSummaryController(dayKey: day, sleep: sleep, notes: notes);

  Future<MorningSummaryController> loaded({String day = sleepToday}) async {
    final page = controller(day: day);
    await page.load();
    return page;
  }

  test('a night that met the need is the hit the plan state', () async {
    final page = await loaded();

    expect(page.pageState, MorningSummaryPageState.hitThePlan);
  });

  test('a bed time an hour or more late is the missed state', () async {
    when(
      () => sleep.fetchMorningSummary(any()),
    ).thenAnswer((_) async => morningSummaryFixture(bedDeltaMin: 123));
    final page = await loaded();

    expect(page.pageState, MorningSummaryPageState.missed);
    expect(page.lateMin, 123);
  });

  test('an early wake without a late night is the up early state', () async {
    when(() => sleep.fetchMorningSummary(any())).thenAnswer(
      (_) async => morningSummaryFixture(
        bedDeltaMin: 6,
        wakeDeltaMin: -18,
        asleepMin: 441,
      ),
    );
    final page = await loaded();

    expect(page.pageState, MorningSummaryPageState.wokeBeforeAlarm);
    expect(page.earlyMin, 18);
  });

  test(
    'a short night with no late start or early wake is a little short',
    () async {
      when(() => sleep.fetchMorningSummary(any())).thenAnswer(
        (_) async => morningSummaryFixture(
          bedDeltaMin: 5,
          wakeDeltaMin: 2,
          asleepMin: 400,
        ),
      );
      final page = await loaded();

      expect(page.pageState, MorningSummaryPageState.aLittleShort);
      expect(page.shortfallMin, 50);
    },
  );

  test('a late night wins over an early wake', () async {
    when(() => sleep.fetchMorningSummary(any())).thenAnswer(
      (_) async => morningSummaryFixture(bedDeltaMin: 60, wakeDeltaMin: -20),
    );
    final page = await loaded();

    expect(page.pageState, MorningSummaryPageState.missed);
  });

  test('59 minutes late is not yet the missed state', () async {
    when(() => sleep.fetchMorningSummary(any())).thenAnswer(
      (_) async => morningSummaryFixture(bedDeltaMin: 59, wakeDeltaMin: -20),
    );
    final page = await loaded();

    expect(page.pageState, MorningSummaryPageState.wokeBeforeAlarm);
  });

  test('an early wake wins over a met need', () async {
    when(() => sleep.fetchMorningSummary(any())).thenAnswer(
      (_) async => morningSummaryFixture(
        bedDeltaMin: 6,
        wakeDeltaMin: -10,
        asleepMin: 470,
      ),
    );
    final page = await loaded();

    expect(page.pageState, MorningSummaryPageState.wokeBeforeAlarm);
  });

  test('nine minutes early leaves the met need in charge', () async {
    when(() => sleep.fetchMorningSummary(any())).thenAnswer(
      (_) async => morningSummaryFixture(
        bedDeltaMin: 6,
        wakeDeltaMin: -9,
        asleepMin: 470,
      ),
    );
    final page = await loaded();

    expect(page.pageState, MorningSummaryPageState.hitThePlan);
  });

  test('a night exactly on the need hits the plan', () async {
    when(() => sleep.fetchMorningSummary(any())).thenAnswer(
      (_) async => morningSummaryFixture(
        bedDeltaMin: 2,
        wakeDeltaMin: 1,
        asleepMin: 450,
      ),
    );
    final page = await loaded();

    expect(page.pageState, MorningSummaryPageState.hitThePlan);
    expect(page.asleepDeltaMin, 0);
  });

  test('a sleep goal is what the night is held against', () async {
    when(() => sleep.fetchMorningSummary(any())).thenAnswer(
      (_) async => const MorningSummary(
        dayKey: sleepToday,
        plan: MorningSummaryPlan(
          bed: '00:30',
          wake: '06:30',
          sleepNeedMin: 480,
          targetMin: 360,
        ),
        actual: MorningSummaryActual(
          bed: '00:32',
          wake: '06:34',
          asleepMin: 362,
        ),
      ),
    );
    final page = await loaded();

    expect(page.needMin, 360);
    expect(page.fromGoal, isTrue);
    expect(page.asleepDeltaMin, 2);
    expect(page.pageState, MorningSummaryPageState.hitThePlan);
  });

  test('the deltas fall back to the clock times when not served', () async {
    when(() => sleep.fetchMorningSummary(any())).thenAnswer(
      (_) async => const MorningSummary(
        dayKey: sleepToday,
        plan: MorningSummaryPlan(
          bed: '22:45',
          wake: '06:30',
          sleepNeedMin: 450,
        ),
        actual: MorningSummaryActual(
          bed: '00:48',
          wake: '06:12',
          asleepMin: 362,
        ),
      ),
    );
    final page = await loaded();

    expect(page.bedDeltaMin, 123);
    expect(page.wakeDeltaMin, -18);
    expect(page.lateMin, 123);
    expect(page.earlyMin, 18);
    expect(page.asleepDeltaMin, -88);
    expect(page.shortfallMin, 88);
    expect(page.pageState, MorningSummaryPageState.missed);
  });

  test('a summary without numbers is a little short', () async {
    when(
      () => sleep.fetchMorningSummary(any()),
    ).thenAnswer((_) async => const MorningSummary(dayKey: sleepToday));
    final page = await loaded();

    expect(page.pageState, MorningSummaryPageState.aLittleShort);
    expect(page.bedDeltaMin, isNull);
    expect(page.wakeDeltaMin, isNull);
    expect(page.asleepDeltaMin, isNull);
  });

  test('the alarm and streak values come from the night', () async {
    final page = await loaded();

    expect(page.alarmFiredAt, DateTime.utc(2026, 12, 5, 1));
    expect(page.alarmSkipped, isFalse);
    expect(page.alarmStoppedAt, DateTime.utc(2026, 12, 5, 1, 1));
    expect(page.stopTaps, 1);
    expect(page.streak, 3);
  });

  test('a skipped alarm carries no fired or stopped time', () async {
    when(() => sleep.fetchMorningSummary(any())).thenAnswer(
      (_) async => morningSummaryFixture(
        alarm: const MorningSummaryAlarm(skipped: true),
      ),
    );
    final page = await loaded();

    expect(page.alarmSkipped, isTrue);
    expect(page.alarmFiredAt, isNull);
    expect(page.alarmStoppedAt, isNull);
    expect(page.stopTaps, isNull);
  });

  test('the dots cover the seven days ending on the night', () async {
    final page = await loaded();

    final nights = page.weekNights;
    expect(nights, hasLength(7));
    expect(nights.first!.dayKey, '2026-11-29');
    expect(nights.map((night) => night?.result), [
      'hit',
      'hit',
      'near',
      'hit',
      'miss',
      'hit',
      null,
    ]);
  });

  test('the dots end on the shown night after a day change', () async {
    final page = await loaded(day: sleepFriday);

    final nights = page.weekNights;
    expect(nights, hasLength(7));
    expect(nights.first, isNull);
    expect(nights.last!.dayKey, '2026-12-04');
    expect(nights.last!.result, 'hit');
  });

  test('a plan failure leaves every dot empty', () async {
    when(() => sleep.fetchPlan()).thenThrow(Exception('offline'));
    final page = await loaded();

    expect(page.weekNights, everyElement(isNull));
    expect(page.pageState, MorningSummaryPageState.hitThePlan);
  });

  test('the note comes from its slot and a failure leaves it null', () async {
    when(
      () => notes.fetchDay(any()),
    ).thenAnswer((_) async => notesFixture('plan hit'));
    final page = await loaded();
    expect(page.note, 'plan hit');

    when(() => notes.fetchDay(any())).thenThrow(Exception('offline'));
    final failed = await loaded();
    expect(failed.note, isNull);
  });

  test('the loading state stays until the night answers', () async {
    final answer = Completer<void>();
    when(() => sleep.fetchMorningSummary(any())).thenAnswer((_) async {
      await answer.future;
      return morningSummaryFixture();
    });
    final page = controller();
    unawaited(page.load());

    expect(page.pageState, MorningSummaryPageState.loading);

    answer.complete();
    await Future<void>.delayed(Duration.zero);
    expect(page.pageState, MorningSummaryPageState.hitThePlan);
  });

  test('a server failure is the failed state', () async {
    when(() => sleep.fetchMorningSummary(any())).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/morning-summary',
      ),
    );
    final page = await loaded();

    expect(page.pageState, MorningSummaryPageState.failed);
  });

  test('setDay reads the new night', () async {
    final page = await loaded();
    when(
      () => sleep.fetchMorningSummary(sleepFriday),
    ).thenAnswer((_) async => morningSummaryFixture(dayKey: sleepFriday));

    await page.setDay(sleepFriday);

    expect(page.dayKey.value, sleepFriday);
    expect(page.summary.value!.dayKey, sleepFriday);
    verify(() => sleep.fetchMorningSummary(sleepFriday)).called(1);
  });

  test('setDay on the same night reads nothing again', () async {
    final page = await loaded();
    clearInteractions(sleep);

    await page.setDay(sleepToday);

    verifyNever(() => sleep.fetchMorningSummary(any()));
  });

  test('a sleep change on the shown day reads the night again', () async {
    final page = controller()..onInit();
    await pumpEventQueue();
    expect(page.summary.value!.deltas!.bedMin, 7);
    clearInteractions(sleep);
    when(
      () => sleep.fetchMorningSummary(sleepToday),
    ).thenAnswer((_) async => morningSummaryFixture(bedDeltaMin: 99));

    changes.add(sleepToday);
    await pumpEventQueue();

    verify(() => sleep.fetchMorningSummary(sleepToday)).called(1);
    expect(page.summary.value!.deltas!.bedMin, 99);
    expect(page.pageState, MorningSummaryPageState.missed);
    page.onClose();
  });

  test('a sleep change on another day reads nothing', () async {
    final page = controller()..onInit();
    await pumpEventQueue();
    clearInteractions(sleep);

    changes.add(sleepFriday);
    await pumpEventQueue();

    verifyNever(() => sleep.fetchMorningSummary(any()));
    page.onClose();
  });

  test('a sleep change follows the day after setDay', () async {
    final page = controller()..onInit();
    await pumpEventQueue();
    when(
      () => sleep.fetchMorningSummary(sleepFriday),
    ).thenAnswer((_) async => morningSummaryFixture(dayKey: sleepFriday));
    await page.setDay(sleepFriday);
    clearInteractions(sleep);

    changes.add(sleepToday);
    await pumpEventQueue();
    verifyNever(() => sleep.fetchMorningSummary(any()));

    changes.add(sleepFriday);
    await pumpEventQueue();
    verify(() => sleep.fetchMorningSummary(sleepFriday)).called(1);
    page.onClose();
  });

  test('closing the page cancels its sleep subscription', () async {
    final page = controller()..onInit();
    await pumpEventQueue();
    expect(changes.hasListener, isTrue);

    page.onClose();

    expect(changes.hasListener, isFalse);
  });

  test('an older read of the same day cannot overwrite a newer one', () async {
    final older = Completer<void>();
    var calls = 0;
    when(() => sleep.fetchMorningSummary(sleepToday)).thenAnswer((_) async {
      calls++;
      if (calls == 1) {
        await older.future;
        return morningSummaryFixture(bedDeltaMin: 99);
      }
      return morningSummaryFixture(bedDeltaMin: 7);
    });
    final page = controller();
    unawaited(page.load());
    await page.load();
    expect(page.summary.value!.deltas!.bedMin, 7);

    older.complete();
    await pumpEventQueue();

    expect(page.summary.value!.deltas!.bedMin, 7);
    expect(page.status.value, LoadStatus.ready);
  });

  test('a night read that started on another day publishes nothing', () async {
    final firstAnswer = Completer<void>();
    when(() => sleep.fetchMorningSummary(sleepToday)).thenAnswer((_) async {
      await firstAnswer.future;
      return morningSummaryFixture(bedDeltaMin: 99);
    });
    final page = controller();
    unawaited(page.load());

    when(
      () => sleep.fetchMorningSummary(sleepFriday),
    ).thenAnswer((_) async => morningSummaryFixture(dayKey: sleepFriday));
    await page.setDay(sleepFriday);
    firstAnswer.complete();
    await Future<void>.delayed(Duration.zero);

    expect(page.dayKey.value, sleepFriday);
    expect(page.summary.value!.dayKey, sleepFriday);
    expect(page.pageState, MorningSummaryPageState.hitThePlan);
  });
}
