import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/goals.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/sleep_plan.dart';
import 'package:heliolytics/data/models/user_profile_details.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/strap/alarms/strap_alarm_service.dart';
import 'package:heliolytics/modules/sleep_plan/controllers/sleep_plan_controller.dart';

import '../../../support/fake_alarm_strap.dart';
import '../sleep_plan_test_support.dart';

void main() {
  late MockSleepService sleep;
  late MockProfileService profile;
  late MockDailyMetricsService daily;
  late MockGoalsService goals;
  late MockNotesService notes;
  late FakeAlarmStrap strap;
  late StrapAlarmService alarms;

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
    goals = MockGoalsService();
    when(() => goals.fetch()).thenAnswer((_) async => _goals());
    notes = MockNotesService();
    when(() => notes.fetchDay(any())).thenAnswer((_) async => notesFixture());
    when(
      () => profile.fetchProfile(),
    ).thenAnswer((_) async => profileFixture());
    when(() => profile.submitSleepNeed(any())).thenAnswer((_) async {});
    strap = FakeAlarmStrap()..put(0, flags: 0x04);
    alarms = StrapAlarmService(
      band: FakeAlarmBand(strap),
      now: () => DateTime.utc(2026, 12, 5),
      log: (_) {},
    );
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
    goals: goals,
    daily: daily,
    notes: notes,
    connectivity: connectivity ?? ConnectivityState(),
    reminder: reminderStorage(),
    alarms: alarms,
    wakeBuzz: wakeBuzzStorage(),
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

  test('a plan from the saved copy is the offline state', () async {
    final connectivity = ConnectivityState();
    final controller = await loaded(connectivity: connectivity);

    expect(controller.pageState, SleepPlanPageState.set);

    connectivity.markSavedCopy(DateTime.utc(2026, 12, 4, 21));

    expect(controller.offline, isTrue);
    expect(controller.pageState, SleepPlanPageState.offline);
    expect(controller.canSave, isFalse);
  });

  test('a plan with no wake time is not set', () async {
    final controller = await loaded(
      plan: planFixture(set: false, wakeWeekday: null, wakeWeekend: null),
    );

    expect(controller.pageState, SleepPlanPageState.notSet);
    expect(controller.bedtime, isNull);
    expect(controller.needMin, 480);
  });

  test('a saved wake time with no lights out yet stays set', () async {
    final controller = await loaded(
      plan: planFixture(set: false, sleepNeedMin: null),
    );

    expect(controller.pageState, SleepPlanPageState.set);
    expect(controller.bedtime, isNull);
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
    expect(controller.draftDaysMask.value, '1111111');
    controller.setDraftWake('07:00');
    controller.selectWakeTarget(WakeTarget.weekdays);
    expect(controller.draftWake.value, '07:00');
    controller.selectWakeTarget(WakeTarget.weekend);
    expect(controller.draftWake.value, '07:00');
  });

  test(
    'todayOnPlan reads the mask bit for the day, weekends included',
    () async {
      final controller = await loaded(plan: planFixture(daysMask: '1111110'));
      final sunday = await loaded(
        plan: planFixture(daysMask: '1111110'),
        today: '2026-12-06',
      );

      expect(controller.todayOnPlan, isTrue);
      expect(sunday.todayOnPlan, isFalse);
    },
  );

  test('every day copies the weekday wake to the weekend', () async {
    SleepPlanUpdate? sent;
    when(() => sleep.savePlan(any())).thenAnswer((invocation) async {
      sent = invocation.positionalArguments.first as SleepPlanUpdate;
      return planFixture(wakeWeekday: '06:30', wakeWeekend: '06:30');
    });
    final controller = await loaded();
    controller.openEditWake();

    controller.selectWakeTarget(WakeTarget.everyDay);
    await controller.saveWake();

    expect(controller.draftWake.value, '06:30');
    expect(sent!.wakeWeekend, '06:30');
  });

  test('a need save refreshes the profile too', () async {
    var saved = false;
    when(() => profile.fetchProfile()).thenAnswer(
      (_) async => saved
          ? profileFixture(sleepNeedMin: 510, sleepNeedSource: 'user')
          : profileFixture(sleepNeedMin: 450),
    );
    when(() => profile.submitSleepNeed(any())).thenAnswer((_) async {
      saved = true;
    });
    when(() => sleep.fetchPlan()).thenAnswer(
      (_) async => saved
          ? planFixture(sleepNeedMin: 510)
          : planFixture(sleepNeedMin: 450),
    );
    final controller = newController();
    await controller.load();
    controller.openEditNeed();
    controller.selectNeed(510);

    final ok = await controller.saveNeed();

    expect(ok, isTrue);
    expect(controller.needSource, 'user');
    expect(controller.needMin, 510);
  });

  test(
    'saving an untouched need with none known stores the shown need',
    () async {
      when(() => profile.fetchProfile()).thenAnswer(
        (_) async => profileFixture(sleepNeedMin: null, sleepNeedSource: null),
      );
      final controller = await loaded(
        plan: planFixture(set: false, sleepNeedMin: null),
      );
      controller.openEditNeed();

      expect(
        controller.draftNeedMin.value,
        SleepPlanController.fallbackNeedMin,
      );
      await controller.saveNeed();

      verify(
        () => profile.submitSleepNeed(SleepPlanController.fallbackNeedMin),
      ).called(1);
    },
  );

  test('a day toggle flips one mask night', () async {
    final controller = await loaded();
    controller.openEditWake();

    controller.toggleDraftDay(5);

    expect(controller.draftDaysMask.value, '1111110');
    expect(controller.draftDays[5], isTrue);
    expect(controller.draftDays[6], isFalse);
  });

  test('the first plan is previewed with the saved sleep goal', () async {
    when(() => goals.fetch()).thenAnswer((_) async => _goals(sleepMin: 360));
    final controller = await loaded(plan: const SleepPlan());
    controller.openEditWake();
    controller.setDraftWake('08:00');

    expect(controller.draftBedtime, '02:00');
    expect(controller.targetSource, SleepTargetSource.goal);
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
    expect(sent!.daysMask, '1111111');
    verify(() => sleep.markChanged(sleepToday)).called(1);
  });

  test('a failed plan save reports no change', () async {
    when(() => sleep.savePlan(any())).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: SleepService.planPath,
      ),
    );
    final controller = await loaded();
    controller.openEditWake();

    expect(await controller.saveWake(), isFalse);

    verifyNever(() => sleep.markChanged(any()));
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

  test(
    'no stored plan saves the wake times and mask the sheet shows',
    () async {
      SleepPlanUpdate? sent;
      when(() => sleep.savePlan(any())).thenAnswer((invocation) async {
        sent = invocation.positionalArguments.first as SleepPlanUpdate;
        return planFixture(
          wakeWeekday: '07:00',
          wakeWeekend: '07:00',
          daysMask: '1111111',
        );
      });
      final controller = await loaded(
        plan: planFixture(
          set: false,
          sleepNeedMin: null,
          wakeWeekday: null,
          wakeWeekend: null,
          daysMask: null,
          windDownLeadMin: null,
          nights: const [],
        ),
      );

      controller.openEditWake();

      expect(controller.draftWake.value, '07:00');
      expect(controller.draftDaysMask.value, '1111111');
      expect(controller.draftDays, everyElement(isTrue));

      expect(await controller.saveWake(), isTrue);
      expect(sent!.wakeWeekday, '07:00');
      expect(sent!.wakeWeekend, '07:00');
      expect(sent!.daysMask, '1111111');
    },
  );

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

  test('a 4xx keeps the server message and closes the sheet', () async {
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
    expect(controller.editWakeOpen.value, isFalse);
    expect(controller.pageState, SleepPlanPageState.set);
  });

  test(
    'retry re-sends the same draft and clears the failure on success',
    () async {
      var attempts = 0;
      SleepPlanUpdate? sent;
      when(() => sleep.savePlan(any())).thenAnswer((invocation) async {
        attempts++;
        sent = invocation.positionalArguments.first as SleepPlanUpdate;
        if (attempts == 1) {
          throw const ApiException(
            type: ApiFailureType.serverError,
            path: SleepService.planPath,
          );
        }
        return planFixture(
          wakeWeekday: '07:00',
          wakeWeekend: '07:00',
          daysMask: '1111111',
        );
      });
      final controller = await loaded();
      controller.openEditWake();
      controller.selectWakeTarget(WakeTarget.everyDay);
      controller.setDraftWake('07:00');

      expect(await controller.saveWake(), isFalse);
      expect(controller.saveFailed.value, isTrue);
      final failedDraft = sent!;

      expect(await controller.retrySave(), isTrue);

      expect(attempts, 2);
      expect(sent!.wakeWeekday, failedDraft.wakeWeekday);
      expect(sent!.wakeWeekend, failedDraft.wakeWeekend);
      expect(sent!.daysMask, failedDraft.daysMask);
      expect(controller.saveFailed.value, isFalse);
      expect(controller.saveError.value, isNull);
      expect(controller.pageState, SleepPlanPageState.saved);
    },
  );

  test('the wind-down row follows the reminder switch', () async {
    final settings = reminderStorage();
    final controller = SleepPlanController(
      sleep: sleep,
      profile: profile,
      goals: goals,
      daily: daily,
      notes: notes,
      connectivity: ConnectivityState(),
      reminder: settings,
      alarms: alarms,
      wakeBuzz: wakeBuzzStorage(),
      today: () => sleepToday,
    );
    await controller.load();

    expect(controller.windDownOn, isFalse);

    await settings.setEnabled(true);

    expect(controller.windDownOn, isTrue);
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

  test('the plan target is the goal once one is stored', () async {
    when(() => sleep.fetchPlan()).thenAnswer(
      (_) async =>
          planFixture(targetMin: 480, targetSource: SleepTargetSource.goal),
    );
    final controller = newController();
    await controller.load();

    expect(controller.targetMin, 480);
    expect(controller.targetSource, SleepTargetSource.goal);
  });

  test(
    'a saved goal reports the minutes, reads the plan and clears on edit',
    () async {
      var reads = 0;
      when(() => sleep.fetchPlan()).thenAnswer((_) async {
        reads += 1;
        return planFixture(
          targetMin: 480,
          targetSource: SleepTargetSource.goal,
        );
      });
      final controller = newController();
      await controller.load();

      await controller.onGoalSaved(480);

      expect(reads, 2);
      expect(controller.goalSavedMin.value, 480);
      expect(controller.saved.value, isFalse);

      controller.openEditWake();
      expect(controller.goalSavedMin.value, isNull);
    },
  );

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
    expect(controller.editNeedOpen.value, isFalse);
    expect(controller.pageState, SleepPlanPageState.set);
  });

  test('todayOnPlan follows the mask for the day', () async {
    final saturday = await loaded();
    final friday = await loaded(today: sleepFriday);

    expect(saturday.todayOnPlan, isFalse);
    expect(friday.todayOnPlan, isTrue);
  });

  test('Friday night wakes by the weekend time, Sunday night by the weekday '
      'time', () async {
    final friday = await loaded(today: sleepFriday);
    final sunday = await loaded(today: '2026-12-06');

    expect(friday.tonightWake, '08:00');
    expect(sunday.tonightWake, '06:30');
  });

  test('a night the mask leaves off is off whatever today is', () async {
    // 0111111 turns Monday off: Sunday night ends on Monday.
    final sunday = await loaded(
      plan: planFixture(daysMask: '0111111', bedtime: null),
      today: '2026-12-06',
    );
    final monday = await loaded(
      plan: planFixture(daysMask: '0111111'),
      today: '2026-12-07',
    );

    expect(sunday.tonightOff, isTrue);
    expect(sunday.tonightWake, '06:30');
    expect(monday.tonightOff, isFalse);
  });

  test('a failed day chip after a landed save never says saved', () async {
    var calls = 0;
    when(() => sleep.savePlan(any())).thenAnswer((_) async {
      calls++;
      if (calls == 2) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: SleepService.planPath,
        );
      }
      return planFixture();
    });
    final controller = await loaded();
    controller.openEditWake();
    expect(await controller.saveWake(), isTrue);
    expect(controller.saved.value, isTrue);

    final pending = controller.toggleNight(0);

    expect(controller.saved.value, isFalse);
    expect(await pending, isFalse);
    expect(controller.saveFailed.value, isTrue);
    expect(controller.saved.value, isFalse);
    expect(controller.pageState, SleepPlanPageState.set);
  });

  test('a new save clears the goal toast and a landed save', () async {
    final gate = Completer<SleepPlan>();
    when(() => sleep.savePlan(any())).thenAnswer((_) => gate.future);
    final controller = await loaded();
    await controller.onGoalSaved(480);
    controller.saved.value = true;

    final pending = controller.toggleNight(1);

    expect(controller.goalSavedMin.value, isNull);
    expect(controller.saved.value, isFalse);
    gate.complete(planFixture(daysMask: '1011100'));
    expect(await pending, isTrue);
    expect(controller.saved.value, isTrue);
  });

  test('a retry that fails again keeps the draft for the next retry', () async {
    final sent = <SleepPlanUpdate>[];
    var attempts = 0;
    when(() => sleep.savePlan(any())).thenAnswer((invocation) async {
      sent.add(invocation.positionalArguments.first as SleepPlanUpdate);
      if (++attempts < 3) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: SleepService.planPath,
        );
      }
      return planFixture(wakeWeekday: '07:00', wakeWeekend: '07:00');
    });
    final controller = await loaded();
    controller.openEditWake();
    controller.selectWakeTarget(WakeTarget.everyDay);
    controller.setDraftWake('07:00');

    expect(await controller.saveWake(), isFalse);
    expect(await controller.retrySave(), isFalse);
    expect(controller.saveFailed.value, isTrue);
    expect(controller.saved.value, isFalse);
    expect(await controller.retrySave(), isTrue);

    expect(sent.map((update) => update.wakeWeekday), everyElement('07:00'));
    expect(sent.map((update) => update.daysMask), everyElement('1111111'));
    expect(controller.saveFailed.value, isFalse);
  });

  test('refreshPlan shows a lead another page saved', () async {
    final controller = await loaded();
    when(
      () => sleep.fetchPlan(),
    ).thenAnswer((_) async => planFixture(windDownLeadMin: 30));

    await controller.refreshPlan();

    expect(controller.plan.value?.windDownLeadMin, 30);
    expect(controller.windDownTime, '22:15');
    expect(controller.pageState, SleepPlanPageState.set);
  });

  test('a refresh that lands after a save does not overwrite it', () async {
    final controller = await loaded();
    final stale = Completer<SleepPlan>();
    when(() => sleep.fetchPlan()).thenAnswer((_) => stale.future);
    final refresh = controller.refreshPlan();
    when(
      () => sleep.savePlan(any()),
    ).thenAnswer((_) async => planFixture(daysMask: '1011100'));

    expect(await controller.toggleNight(1), isTrue);
    stale.complete(planFixture());
    await refresh;

    expect(controller.plan.value?.daysMask, '1011100');
  });

  test('a failed refresh keeps the plan shown', () async {
    final controller = await loaded();
    when(() => sleep.fetchPlan()).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: SleepService.planPath,
      ),
    );

    await controller.refreshPlan();

    expect(controller.pageState, SleepPlanPageState.set);
    expect(controller.plan.value?.bedtime, '22:45');
  });

  test('tonight follows the day the sleep ends on, as bedtime does', () async {
    // Friday night ends on Saturday: the weekend wake, and the default
    // 1111100 mask leaves Saturday off, so there is no lights out.
    final friday = await loaded(today: sleepFriday);
    expect(friday.tonightWake, '08:00');
    expect(friday.tonightOff, isTrue);
    expect(planFixture().nextWake(sleepFriday), friday.tonightWake);

    final thursday = await loaded(today: '2026-12-03');
    expect(thursday.tonightWake, '06:30');
    expect(thursday.tonightOff, isFalse);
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
    expect(controller.learningScores[5], isNull);
  });

  test('the learning grid holds the worn nights bands and today', () async {
    const bands = [
      ReadinessBand.good,
      ReadinessBand.fair,
      ReadinessBand.good,
      ReadinessBand.good,
      ReadinessBand.good,
      ReadinessBand.fair,
      ReadinessBand.good,
      ReadinessBand.good,
      ReadinessBand.good,
    ];
    when(
      () => daily.fetchRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer(
      (_) async => [
        for (var index = 0; index < bands.length; index++)
          dayMetricFixture(
            shiftDayKey(sleepToday, -(bands.length - index)),
            sleepScore: 80,
            band: bands[index],
          ),
        dayMetricFixture(sleepToday, sleepScore: 88, band: ReadinessBand.good),
      ],
    );
    final controller = await loaded(
      plan: planFixture(nightsWorn: const SleepPlanNights(n: 9, of: 14)),
    );

    expect(controller.learningWornCells, 9);
    expect(controller.learningTodayCell, 9);
    expect(controller.learningGrid.take(9), bands);
    expect(controller.learningGrid[9], isNull);
    expect(
      controller.learningGrid.skip(10).every((band) => band == null),
      isTrue,
    );
  });

  test(
    'a worn night without a sleep score leaves its grid cell empty',
    () async {
      when(
        () => daily.fetchRange(
          from: any(named: 'from'),
          to: any(named: 'to'),
        ),
      ).thenAnswer(
        (_) async => [
          dayMetricFixture(
            shiftDayKey(sleepToday, -1),
            band: ReadinessBand.good,
          ),
        ],
      );
      final controller = await loaded(
        plan: planFixture(nightsWorn: const SleepPlanNights(n: 1, of: 14)),
      );

      expect(controller.learningGrid.first, isNull);
    },
  );

  test('the wake buzz row follows the named strap alarm', () async {
    final controller = await loaded();

    expect(controller.wakeAlarmOn, isTrue);

    await alarms.setEnabled(0, false);

    expect(controller.wakeAlarmOn, isFalse);
  });

  test('an alarm read that fails leaves the wake buzz row not read', () async {
    strap.silentLists = 1;
    final controller = await loaded();

    expect(controller.wakeAlarmOn, isNull);
  });

  test('a strap with no alarm leaves the wake buzz row not read', () async {
    strap.records.clear();
    final controller = await loaded();

    expect(controller.wakeAlarmOn, isNull);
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

  test(
    'an older load never replaces the newer plan or its side reads',
    () async {
      final firstPlan = Completer<SleepPlan>();
      final secondPlan = Completer<SleepPlan>();
      final firstProfile = Completer<UserProfileDetails>();
      final secondProfile = Completer<UserProfileDetails>();
      final firstHistory = Completer<List<DayMetric>>();
      final secondHistory = Completer<List<DayMetric>>();
      var plans = 0;
      var profiles = 0;
      var histories = 0;
      when(
        () => sleep.fetchPlan(),
      ).thenAnswer((_) => (plans++ == 0 ? firstPlan : secondPlan).future);
      when(() => profile.fetchProfile()).thenAnswer(
        (_) => (profiles++ == 0 ? firstProfile : secondProfile).future,
      );
      when(
        () => daily.fetchRange(
          from: any(named: 'from'),
          to: any(named: 'to'),
        ),
      ).thenAnswer(
        (_) => (histories++ == 0 ? firstHistory : secondHistory).future,
      );
      final controller = newController();

      final first = controller.load();
      final second = controller.load();

      secondPlan.complete(planFixture(bedtime: '07:00'));
      secondProfile.complete(profileFixture(sleepNeedMin: 500));
      secondHistory.complete([
        dayMetricFixture(sleepToday, sleepScore: 88, band: ReadinessBand.good),
      ]);
      await second;
      expect(controller.bedtime, '07:00');

      firstPlan.complete(planFixture(bedtime: '06:00'));
      firstProfile.complete(profileFixture(sleepNeedMin: 450));
      firstHistory.complete([
        dayMetricFixture(
          '2026-11-06',
          sleepScore: 71,
          band: ReadinessBand.fair,
        ),
      ]);
      await first;

      expect(controller.bedtime, '07:00');
      expect(controller.profile.value?.sleepNeedMin, 500);
      expect(controller.history.single.sleepScore, 88);
    },
  );
}

Goals _goals({int? sleepMin}) => Goals(
  sleepMin: sleepMin,
  limits: const GoalLimits(
    steps: GoalLimit(min: 1000, max: 50000, step: 500),
    sleepMin: GoalLimit(min: 300, max: 720, step: 15),
    activeHours: GoalLimit(min: 1, max: 24, step: 1),
    workoutsPerWeek: GoalLimit(min: 1, max: 14, step: 1),
    activeKcal: GoalLimit(min: 100, max: 2000, step: 50),
  ),
);
