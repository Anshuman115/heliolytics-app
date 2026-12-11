import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/sleep_plan.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/modules/sleep_plan/controllers/sleep_plan_controller.dart';

import '../sleep_plan_test_support.dart';

void main() {
  late MockSleepService sleep;
  late MockProfileService profile;
  late MockDailyMetricsService daily;
  late MockNotesService notes;

  setUpAll(() {
    registerFallbackValue(
      const SleepPlanUpdate(
        wakeWeekday: '06:30',
        wakeWeekend: '08:00',
        daysMask: '1111100',
      ),
    );
  });

  setUp(() {
    sleep = MockSleepService();
    profile = MockProfileService();
    daily = MockDailyMetricsService();
    notes = MockNotesService();
    when(() => notes.fetchDay(any())).thenAnswer((_) async => notesFixture());
    when(
      () => profile.fetchProfile(),
    ).thenAnswer((_) async => profileFixture());
    when(() => profile.submitSleepNeed(any())).thenAnswer((_) async {});
    when(
      () => daily.fetchRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((_) async => const <DayMetric>[]);
  });

  SleepPlanController newController({
    ConnectivityState? connectivity,
    String today = sleepToday,
  }) => SleepPlanController(
    sleep: sleep,
    profile: profile,
    daily: daily,
    notes: notes,
    connectivity: connectivity ?? ConnectivityState(),
    today: () => today,
  );

  Future<SleepPlanController> loaded({
    SleepPlan? plan,
    ConnectivityState? connectivity,
    String today = sleepToday,
  }) async {
    when(
      () => sleep.fetchPlan(),
    ).thenAnswer((_) async => plan ?? planFixture());
    final controller = newController(connectivity: connectivity, today: today);
    await controller.load();
    return controller;
  }

  test('starts in loading before the fetch finishes', () {
    expect(newController().pageState, SleepPlanPageState.loading);
  });

  test('a failed plan read is the failed state', () async {
    when(() => sleep.fetchPlan()).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: SleepService.planPath,
        statusCode: 500,
      ),
    );
    final controller = newController();

    await controller.load();

    expect(controller.status.value, LoadStatus.failed);
    expect(controller.pageState, SleepPlanPageState.failed);
  });

  test('an unconfigured API is the failed state', () async {
    when(() => sleep.fetchPlan()).thenThrow(const ApiNotConfigured());
    final controller = newController();

    await controller.load();

    expect(controller.status.value, LoadStatus.notConfigured);
    expect(controller.pageState, SleepPlanPageState.failed);
  });

  test('a plan from the saved copy is the offline state', () async {
    final connectivity = ConnectivityState();
    final controller = await loaded(connectivity: connectivity);

    expect(controller.pageState, SleepPlanPageState.set);

    connectivity.markSavedCopy(DateTime.utc(2026, 12, 4, 21));

    expect(controller.offline, isTrue);
    expect(controller.pageState, SleepPlanPageState.offline);
    expect(controller.canSave, isFalse);
  });

  test('a plan with no lights out time is not set', () async {
    final controller = await loaded(plan: planFixture(set: false));

    expect(controller.pageState, SleepPlanPageState.notSet);
    expect(controller.bedtime, isNull);
    expect(controller.needMin, 480);
  });

  test('a plan still learning the need is the learning state', () async {
    final controller = await loaded(
      plan: planFixture(nightsWorn: const SleepPlanNights(n: 9, of: 14)),
    );

    expect(controller.pageState, SleepPlanPageState.learning);
    expect(controller.learning, isTrue);
    expect(controller.wornNights, 9);
    expect(controller.learningNights, 14);
  });

  test('a settled plan with nights is the set state', () async {
    final controller = await loaded(
      plan: planFixture(
        nightsWorn: const SleepPlanNights(n: 14, of: 14),
        nights: planNights(),
      ),
    );

    expect(controller.pageState, SleepPlanPageState.set);
    expect(controller.learning, isFalse);
  });

  test('the need sheet drafts the served need and the age default', () async {
    final controller = await loaded();

    controller.openEditNeed();

    expect(controller.pageState, SleepPlanPageState.editNeed);
    expect(controller.draftNeedMin.value, 480);
    expect(SleepPlanController.needOptionsMin, [420, 480, 540]);

    controller.selectNeed(540);
    expect(controller.draftNeedMin.value, 540);

    controller.useAgeDefault();
    expect(controller.draftNeedMin.value, isNull);
  });

  test('the wake sheet drafts both wakes and switches targets', () async {
    final controller = await loaded();

    controller.openEditWake();

    expect(controller.pageState, SleepPlanPageState.editWake);
    expect(controller.wakeTarget.value, WakeTarget.weekdays);
    expect(controller.draftWake.value, '06:30');
    expect(controller.draftDaysMask.value, '1111100');
    expect(controller.draftDays, [true, true, true, true, true, false, false]);

    controller.selectWakeTarget(WakeTarget.weekend);
    expect(controller.draftWake.value, '08:00');
    controller.setDraftWake('07:15');
    expect(controller.draftWake.value, '07:15');

    controller.selectWakeTarget(WakeTarget.everyDay);
    controller.setDraftWake('07:00');
    controller.selectWakeTarget(WakeTarget.weekdays);
    expect(controller.draftWake.value, '07:00');
    controller.selectWakeTarget(WakeTarget.weekend);
    expect(controller.draftWake.value, '07:00');
  });

  test('a day toggle flips one mask night', () async {
    final controller = await loaded();
    controller.openEditWake();

    controller.toggleDraftDay(5);

    expect(controller.draftDaysMask.value, '1111110');
    expect(controller.draftDays[5], isTrue);
    expect(controller.draftDays[6], isFalse);
  });

  test('the wake save sends both wakes and the mask', () async {
    final stored = planFixture(
      wakeWeekday: '07:00',
      wakeWeekend: '07:00',
      daysMask: '1111110',
      bedtime: '23:30',
    );
    SleepPlanUpdate? sent;
    when(() => sleep.savePlan(any())).thenAnswer((invocation) async {
      sent = invocation.positionalArguments.first as SleepPlanUpdate;
      return stored;
    });
    final controller = await loaded();
    controller.openEditWake();
    controller.selectWakeTarget(WakeTarget.everyDay);
    controller.setDraftWake('07:00');
    controller.toggleDraftDay(5);

    final ok = await controller.saveWake();

    expect(ok, isTrue);
    expect(controller.pageState, SleepPlanPageState.saved);
    expect(controller.plan.value, stored);
    expect(controller.bedtime, '23:30');
    expect(controller.editWakeOpen.value, isFalse);
    expect(sent!.wakeWeekday, '07:00');
    expect(sent!.wakeWeekend, '07:00');
    expect(sent!.daysMask, '1111110');
  });

  test('the wake save sends what the sheet holds', () async {
    SleepPlanUpdate? sent;
    when(() => sleep.savePlan(any())).thenAnswer((invocation) async {
      sent = invocation.positionalArguments.first as SleepPlanUpdate;
      return planFixture();
    });
    final controller = await loaded();
    controller.openEditWake();
    controller.selectWakeTarget(WakeTarget.weekend);
    controller.setDraftWake('08:30');
    controller.toggleDraftDay(6);

    await controller.saveWake();

    expect(sent!.wakeWeekday, '06:30');
    expect(sent!.wakeWeekend, '08:30');
    expect(sent!.daysMask, '1111101');
  });

  test('a save in flight reports saving and blocks a second save', () async {
    final completer = Completer<SleepPlan>();
    when(() => sleep.savePlan(any())).thenAnswer((_) => completer.future);
    final controller = await loaded();
    controller.openEditWake();

    final first = controller.saveWake();

    expect(controller.saving.value, isTrue);
    expect(await controller.saveWake(), isFalse);
    verify(() => sleep.savePlan(any())).called(1);

    completer.complete(planFixture());
    expect(await first, isTrue);
    expect(controller.saving.value, isFalse);
    expect(controller.pageState, SleepPlanPageState.saved);
  });

  test('a 4xx keeps the server message and keeps the sheet open', () async {
    when(() => sleep.savePlan(any())).thenThrow(
      const ApiException(
        type: ApiFailureType.clientError,
        path: SleepService.planPath,
        statusCode: 422,
        code: 'invalid_sleep_plan',
        message: 'Wake time must be a local clock time',
      ),
    );
    final controller = await loaded();
    controller.openEditWake();

    final ok = await controller.saveWake();

    expect(ok, isFalse);
    expect(controller.saving.value, isFalse);
    expect(controller.saveFailed.value, isTrue);
    expect(controller.saveError.value?.statusCode, 422);
    expect(controller.saveError.value?.code, 'invalid_sleep_plan');
    expect(
      controller.saveError.value?.message,
      'Wake time must be a local clock time',
    );
    expect(controller.editWakeOpen.value, isTrue);
    expect(controller.pageState, SleepPlanPageState.editWake);
  });

  test('offline blocks both saves before any service call', () async {
    final connectivity = ConnectivityState()..markSavedCopy(DateTime.utc(2026));
    final controller = await loaded(connectivity: connectivity);
    controller.openEditWake();
    controller.openEditNeed();

    expect(await controller.saveWake(), isFalse);
    expect(await controller.saveNeed(), isFalse);
    verifyNever(() => sleep.savePlan(any()));
    verifyNever(() => profile.submitSleepNeed(any()));
  });

  test('the need save writes the profile and reads the plan again', () async {
    var reads = 0;
    when(() => sleep.fetchPlan()).thenAnswer((_) async {
      reads += 1;
      return reads == 1
          ? planFixture()
          : planFixture(sleepNeedMin: 540, bedtime: '22:15');
    });
    final controller = newController();
    await controller.load();
    controller.openEditNeed();
    controller.selectNeed(540);

    final ok = await controller.saveNeed();

    expect(ok, isTrue);
    verify(() => profile.submitSleepNeed(540)).called(1);
    expect(controller.plan.value?.sleepNeedMin, 540);
    expect(controller.pageState, SleepPlanPageState.saved);
    expect(controller.editNeedOpen.value, isFalse);
  });

  test('the age default sends a null need', () async {
    when(() => sleep.fetchPlan()).thenAnswer((_) async => planFixture());
    final controller = newController();
    await controller.load();
    controller.openEditNeed();
    controller.useAgeDefault();

    await controller.saveNeed();

    verify(() => profile.submitSleepNeed(null)).called(1);
  });

  test('a need 4xx keeps its message', () async {
    when(() => sleep.fetchPlan()).thenAnswer((_) async => planFixture());
    when(() => profile.submitSleepNeed(any())).thenThrow(
      const ApiException(
        type: ApiFailureType.clientError,
        path: '/api/profile',
        statusCode: 400,
        message: 'Sleep need is outside 7 to 9 hours',
      ),
    );
    final controller = newController();
    await controller.load();
    controller.openEditNeed();

    expect(await controller.saveNeed(), isFalse);
    expect(
      controller.saveError.value?.message,
      'Sleep need is outside 7 to 9 hours',
    );
    expect(controller.pageState, SleepPlanPageState.editNeed);
  });

  test('todayWake follows the day type', () async {
    final saturday = await loaded();
    final friday = await loaded(today: sleepFriday);

    expect(saturday.todayWake, '08:00');
    expect(saturday.todayOnPlan, isFalse);
    expect(friday.todayWake, '06:30');
    expect(friday.todayOnPlan, isTrue);
  });

  test('the week dots align to the last seven days', () async {
    final controller = await loaded(plan: planFixture(nights: planNights()));

    final week = controller.weekNights;
    expect(week, hasLength(SleepPlanController.weekNightsWindow));
    expect(week.first?.dayKey, '2026-11-29');
    expect(week.first?.result, 'hit');
    expect(week.last, isNull);
    expect(controller.weekOnPlan, 5);
  });

  test('the learning grid aligns 30 days of scores and bands', () async {
    when(
      () => daily.fetchRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer(
      (_) async => [
        dayMetricFixture(
          '2026-11-06',
          sleepScore: 71,
          band: ReadinessBand.fair,
        ),
        dayMetricFixture(sleepToday, sleepScore: 88, band: ReadinessBand.good),
      ],
    );
    final controller = await loaded();

    final days = controller.learningDays;
    expect(days, hasLength(SleepPlanController.learningWindowDays));
    expect(days.first?.sleepScore, 71);
    expect(days.last?.sleepScore, 88);
    expect(controller.learningScores.first, 71);
    expect(controller.learningScores.last, 88);
    expect(controller.learningDots.first, ReadinessBand.fair);
    expect(controller.learningDots.last, ReadinessBand.good);
    expect(controller.learningScores[5], isNull);
  });

  test('the age comes from the profile birth date', () async {
    final controller = await loaded();

    expect(controller.ageYears, 36);
  });

  test('a profile failure leaves the age out and the plan shown', () async {
    when(() => profile.fetchProfile()).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/profile',
      ),
    );
    final controller = await loaded();

    expect(controller.pageState, SleepPlanPageState.set);
    expect(controller.ageYears, isNull);
    expect(controller.needMin, 480);
  });

  test('a daily metrics failure leaves the learning grid empty', () async {
    when(
      () => daily.fetchRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/daily-metrics',
      ),
    );
    final controller = await loaded();

    expect(controller.pageState, SleepPlanPageState.set);
    expect(controller.learningDays, hasLength(30));
    expect(controller.learningScores.every((score) => score == null), isTrue);
  });

  test('a notes failure leaves the hand note null', () async {
    when(() => notes.fetchDay(any())).thenThrow(
      const ApiException(type: ApiFailureType.serverError, path: '/api/notes'),
    );
    final controller = await loaded();

    expect(controller.note, isNull);
    expect(controller.pageState, SleepPlanPageState.set);
  });

  test('the served hand note reads for the row slot', () async {
    when(
      () => notes.fetchDay(any()),
    ).thenAnswer((_) async => notesFixture('learning you'));
    final controller = await loaded();

    expect(controller.note, 'learning you');
  });
}
