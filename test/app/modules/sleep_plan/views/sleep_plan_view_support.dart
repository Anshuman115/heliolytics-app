import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/sleep_plan.dart';
import 'package:heliolytics/app/data/models/strap_wake_alarm.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/modules/sleep_plan/controllers/sleep_plan_controller.dart';

import '../sleep_plan_test_support.dart';

/// The Friday Pen's Sleep plan frames run on, so the hero shows the weekday
/// wake time the frames draw.
const String planToday = '2026-12-04';

/// The six finished nights Pen's set frame draws, ending on [planToday]'s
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

  final MockSleepService sleep = MockSleepService();
  final MockProfileService profile = MockProfileService();
  final MockDailyMetricsService daily = MockDailyMetricsService();
  final MockNotesService notes = MockNotesService();
  final ConnectivityState connectivity = ConnectivityState();

  SleepPlanController put() {
    when(() => notes.fetchDay(any())).thenAnswer(
      (_) async => notesFixture(note),
    );
    when(
      () => profile.fetchProfile(),
    ).thenAnswer((_) async => _profile());
    when(
      () => sleep.fetchWakeAlarm(),
    ).thenAnswer((_) async => const StrapWakeAlarm(enabled: true));
    when(
      () => daily.fetchRange(from: any(named: 'from'), to: any(named: 'to')),
    ).thenAnswer((_) async => days);
    if (pending) {
      when(
        () => sleep.fetchPlan(),
      ).thenAnswer((_) => Completer<SleepPlan>().future);
    } else {
      when(() => sleep.fetchPlan()).thenAnswer((_) async => plan!);
    }
    connectivity.offline.value = offline;
    final controller = SleepPlanController(
      sleep: sleep,
      profile: profile,
      daily: daily,
      notes: notes,
      connectivity: connectivity,
      today: () => planToday,
    );
    Get.put(controller);
    if (openWake) {
      controller.openEditWake();
      controller.setDraftWake('06:30');
    }
    if (openNeed) controller.openEditNeed();
    if (saved) controller.saved.value = true;
    return controller;
  }
}

SleepPlan _setPlan({
  SleepPlanNights? nightsWorn,
  String? bedtime = '22:45',
  String? wakeWeekday = '06:30',
}) => planFixture(
  sleepNeedMin: 450,
  windDownLeadMin: 45,
  nightsWorn: nightsWorn,
  nights: planWeekNights(),
  bedtime: bedtime,
  wakeWeekday: wakeWeekday,
);

UserProfileDetails _profile() => profileFixture(
  birthDate: DateTime.utc(1992, 4, 12),
  sleepNeedMin: 450,
);
