import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/sleep_plan.dart';
import 'package:heliolytics/app/data/services/storage/wake_buzz_storage.dart';
import 'package:heliolytics/app/data/services/strap/alarms/strap_alarm_service.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/app/modules/sleep_plan/controllers/sleep_plan_controller.dart';

import '../../../../support/fake_alarm_strap.dart';
import '../sleep_plan_test_support.dart';
import '../../../../support/memory_settings.dart';

/// The Friday OpenPencil's Sleep plan frames run on, so the hero shows the weekday
/// wake time the frames draw.
const String planToday = '2026-12-04';

/// The six finished nights OpenPencil's set frame draws, ending on [planToday]'s
/// eve.
List<SleepPlanNight> planWeekNights() => const [
  SleepPlanNight(dayKey: '2026-11-28', result: 'hit'),
  SleepPlanNight(dayKey: '2026-11-29', result: 'hit'),
  SleepPlanNight(dayKey: '2026-11-30', result: 'near'),
  SleepPlanNight(dayKey: '2026-12-01', result: 'hit'),
  SleepPlanNight(dayKey: '2026-12-02', result: 'miss'),
  SleepPlanNight(dayKey: '2026-12-03', result: 'hit'),
];

/// The plan and services behind one Sleep plan frame.
class SleepPlanFixture {
  SleepPlanFixture._({
    this.plan,
    this.note,
    this.days = const [],
    this.pending = false,
    this.offline = false,
    this.openWake = false,
    this.openNeed = false,
    this.saved = false,
    this.saveFailed = false,
    this.windDownOn = false,
    this.goalSavedMinutes,
  });

  /// No plan yet: the age's need and a wake time to pick.
  factory SleepPlanFixture.notSet() => SleepPlanFixture._(
    plan: planFixture(
      set: false,
      sleepNeedMin: null,
      wakeWeekday: null,
      wakeWeekend: null,
      daysMask: null,
      windDownLeadMin: null,
      nights: const [],
    ),
    note: 'wake time first',
  );

  /// The saved plan with six finished nights and today's dot.
  factory SleepPlanFixture.set() => SleepPlanFixture._(plan: _setPlan());

  factory SleepPlanFixture.editWake() =>
      SleepPlanFixture._(plan: _setPlan(), openWake: true);

  factory SleepPlanFixture.editNeed() =>
      SleepPlanFixture._(plan: _setPlan(), openNeed: true);

  /// Nine worn nights of the fourteen, with their served bands.
  factory SleepPlanFixture.learning() => SleepPlanFixture._(
    plan: _setPlan(nightsWorn: const SleepPlanNights(n: 9, of: 14)),
    note: 'learning you',
    days: [
      for (var index = 0; index < 9; index++)
        dayMetricFixture(
          shiftDayKey(planToday, -(9 - index)),
          sleepScore: 80,
          band: index == 1 || index == 5
              ? ReadinessBand.fair
              : ReadinessBand.good,
        ),
    ],
  );

  factory SleepPlanFixture.saved() => SleepPlanFixture._(
    plan: _setPlan(bedtime: '23:00', wakeWeekday: '06:45'),
    saved: true,
  );

  /// OpenPencil's goal-saved frame: the plan counts bedtime back from the stored
  /// goal, and the page reports the goal the sheet saved.
  factory SleepPlanFixture.goalSaved() => SleepPlanFixture._(
    plan: _setPlan(
      bedtime: '22:15',
      targetMin: 480,
      targetSource: SleepTargetSource.goal,
    ),
    goalSavedMinutes: 480,
  );

  /// The plan save failed and the page reports it.
  factory SleepPlanFixture.saveFailed() => SleepPlanFixture._(
    plan: _setPlan(bedtime: '23:00', wakeWeekday: '06:45'),
    saveFailed: true,
  );

  /// The plan page with the wind-down reminder row switched on.
  factory SleepPlanFixture.windDownEntry() =>
      SleepPlanFixture._(plan: _setPlan(), windDownOn: true);

  factory SleepPlanFixture.loading() => SleepPlanFixture._(pending: true);

  factory SleepPlanFixture.offline() =>
      SleepPlanFixture._(plan: _setPlan(), offline: true);

  final SleepPlan? plan;
  final String? note;
  final List<DayMetric> days;
  final bool pending;
  final bool offline;
  final bool openWake;
  final bool openNeed;
  final bool saved;
  final bool saveFailed;
  final bool windDownOn;
  final int? goalSavedMinutes;

  final MockSleepService sleep = MockSleepService();
  final MockProfileService profile = MockProfileService();
  final MockDailyMetricsService daily = MockDailyMetricsService();
  final MockNotesService notes = MockNotesService();
  final ConnectivityState connectivity = ConnectivityState();
  final FakeAlarmStrap strap = FakeAlarmStrap();

  SleepPlanController put() {
    when(
      () => notes.fetchDay(any()),
    ).thenAnswer((_) async => notesFixture(note));
    when(() => profile.fetchProfile()).thenAnswer((_) async => _profile());
    strap.put(0, flags: 0x04);
    when(
      () => daily.fetchRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((_) async => days);
    if (pending) {
      when(
        () => sleep.fetchPlan(),
      ).thenAnswer((_) => Completer<SleepPlan>().future);
    } else {
      when(() => sleep.fetchPlan()).thenAnswer((_) async => plan!);
    }
    connectivity.offline.value = offline;
    unawaited(testSettings.set(WindDownReminderStorage.storageKey, windDownOn));
    final reminder = WindDownReminderStorage(testSettings);
    final controller = SleepPlanController(
      sleep: sleep,
      profile: profile,
      daily: daily,
      notes: notes,
      connectivity: connectivity,
      reminder: reminder,
      alarms: StrapAlarmService(
        band: FakeAlarmBand(strap),
        now: () => DateTime.utc(2026, 12, 5),
        log: (_) {},
      ),
      wakeBuzz: WakeBuzzStorage(testSettings),
      today: () => planToday,
    );
    Get.put(controller);
    if (openWake) {
      controller.openEditWake();
      controller.setDraftWake('06:30');
    }
    if (openNeed) controller.openEditNeed();
    if (saved) controller.saved.value = true;
    if (saveFailed) controller.saveFailed.value = true;
    if (goalSavedMinutes != null) {
      controller.goalSavedMin.value = goalSavedMinutes;
    }
    return controller;
  }
}

SleepPlan _setPlan({
  SleepPlanNights? nightsWorn,
  String? bedtime = '22:45',
  String? wakeWeekday = '06:30',
  int? targetMin,
  SleepTargetSource? targetSource,
}) => planFixture(
  sleepNeedMin: 450,
  targetMin: targetMin,
  targetSource: targetSource,
  windDownLeadMin: 45,
  nightsWorn: nightsWorn,
  nights: planWeekNights(),
  bedtime: bedtime,
  wakeWeekday: wakeWeekday,
);

UserProfileDetails _profile() =>
    profileFixture(birthDate: DateTime.utc(1992, 4, 12), sleepNeedMin: 450);
