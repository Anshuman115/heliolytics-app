import 'package:heliolytics/app/modules/health_metrics/controllers/time_to_recover_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/compare_controller.dart';
import 'package:heliolytics/app/data/services/health/recovery_time_summary_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/models/recovery_time_summary.dart';
import 'package:heliolytics/app/data/models/recovery_time.dart';
import 'package:heliolytics/app/data/models/compare_series.dart';
import 'dart:math' as math;
import 'package:heliolytics/app/modules/health_metrics/controllers/vo2_max_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/distance_controller.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/models/vo2_max_day.dart';
import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/active_minutes_day.dart';
import 'package:heliolytics/app/data/models/breathing_day.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/distance_day.dart';
import 'package:heliolytics/app/data/models/energy.dart';
import 'package:heliolytics/app/data/models/floors_day.dart';
import 'package:heliolytics/app/data/models/habit_age_week.dart';
import 'package:heliolytics/app/data/models/heart_points_day.dart';
import 'package:heliolytics/app/data/models/night_vitals.dart';
import 'package:heliolytics/app/data/models/on_your_feet_day.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/regularity_day.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/steps.dart';
import 'package:heliolytics/app/data/models/verdict.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/models/year_trend.dart';
import 'package:heliolytics/app/data/models/your_normal.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/energy_service.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/health/steps_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/active_minutes_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/breathing_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/energy_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/floors_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/habit_age_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/heart_points_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/night_vitals_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/on_your_feet_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/recovery_contributors_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/regularity_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/steps_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/your_normal_controller.dart';

/// The day every fixture draws: Monday 30 November 2026 in OpenPencil.
const String healthDayKey = '2026-11-30';

/// A wall clock minute on [healthDayKey], IST.
DateTime healthIst(int hour, int minute) => DateTime.utc(
  2026,
  11,
  30,
  hour,
  minute,
).subtract(const Duration(hours: 5, minutes: 30));

/// A wall clock minute on [dayKey], IST.
DateTime healthIstOn(String dayKey, int hour, int minute) {
  final parts = dayKey.split("-").map(int.parse).toList();
  return DateTime.utc(
    parts[0],
    parts[1],
    parts[2],
    hour,
    minute,
  ).subtract(const Duration(hours: 5, minutes: 30));
}

mixin HealthTestLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockEnergyService extends Mock implements EnergyService {}

class MockStepsService extends Mock implements StepsService {}

class MockHealthMetricsService extends Mock implements HealthMetricsService {}

class MockSleepService extends Mock implements SleepService {}

class MockNotesService extends Mock implements NotesService {}

class MockDailyMetricsService extends Mock implements DailyMetricsService {}

class MockYourNormalService extends Mock implements YourNormalService {}

class MockProfileService extends Mock implements ProfileService {}

class MockTrendsService extends Mock implements TrendsService {}

class MockActivitiesService extends Mock implements ActivitiesService {}

/// The profile OpenPencil draws: born 1990, male, 178 cm.
UserProfileDetails healthProfile({
  bool withBirthDate = true,
  bool withSex = true,
  double? heightCm = 178,
}) => UserProfileDetails(
  birthDate: withBirthDate ? DateTime.utc(1990, 4, 12) : null,
  sex: withSex ? 'male' : null,
  heightCm: heightCm,
);

/// The five bands of the OpenPencil scale for men 30 to 39.
List<Vo2MaxBand> healthVo2Bands() => const [
  Vo2MaxBand(label: 'Low', high: 38),
  Vo2MaxBand(label: 'Fair', low: 38, high: 42),
  Vo2MaxBand(label: 'Good', low: 42, high: 47),
  Vo2MaxBand(label: 'Great', low: 47, high: 51),
  Vo2MaxBand(label: 'Top', low: 51),
];

/// The four runs the source sheet lists, newest first.
List<Vo2MaxSource> healthVo2Sources() => const [
  Vo2MaxSource(dayKey: '2026-11-30', value: 46.4, sportName: 'Run'),
  Vo2MaxSource(dayKey: '2026-11-26', value: 45.8, sportName: 'Run'),
  Vo2MaxSource(dayKey: '2026-11-22', value: 45.1, sportName: 'Brisk walk'),
  Vo2MaxSource(dayKey: '2026-11-18', value: 45.0, sportName: 'Run'),
];

/// 30 days ending on [healthDayKey], oldest first, with the strip and the
/// line OpenPencil draws: six new estimates and the run values between them.
List<Vo2MaxDayTotal> healthVo2Totals() {
  const anchors = [45.1, 45.4, 45.6, 45.6, 45.1, 45.8, 46.4];
  const anchorDays = [0, 5, 10, 15, 19, 24, 29];
  const newDays = {2, 7, 12, 16, 22, 27};
  double valueAt(int index) {
    for (var anchor = 0; anchor < anchorDays.length; anchor++) {
      final day = anchorDays[anchor];
      if (index == day) return anchors[anchor];
      if (index < day) {
        final from = anchorDays[anchor - 1];
        final span = day - from;
        final ratio = (index - from) / span;
        return anchors[anchor - 1] +
            (anchors[anchor] - anchors[anchor - 1]) * ratio;
      }
    }
    return anchors.last;
  }

  return [
    for (var index = 0; index < 30; index++)
      Vo2MaxDayTotal(
        dayKey: shiftDayKey(healthDayKey, index - 29),
        value: double.parse(valueAt(index).toStringAsFixed(1)),
        classification: newDays.contains(index)
            ? Vo2MaxDayWeight.newEstimate
            : Vo2MaxDayWeight.carried,
      ),
  ];
}

/// The OpenPencil day: 46.4 good for 34, with the scale, the runs and the strip.
Vo2MaxDay healthVo2Max({
  double? value = 46.4,
  String? reason,
  bool withBand = true,
  bool withScale = true,
  List<Vo2MaxSource>? sources,
}) => Vo2MaxDay(
  dayKey: healthDayKey,
  value: value,
  unit: 'ml/kg/min',
  sourceWorkoutIds: const ['act_01J'],
  band: withBand && value != null
      ? const Vo2MaxBand(label: 'Good', low: 42, high: 47)
      : null,
  scale: withScale
      ? Vo2MaxScale(caption: 'FOR MEN 30–39', bands: healthVo2Bands())
      : null,
  fitnessAgeYears: value == null ? null : 34,
  reason: reason,
  sources: value == null ? const [] : sources ?? healthVo2Sources(),
  totals30: value == null ? const [] : healthVo2Totals(),
);

/// The OpenPencil day split by hour: 5.9 km from the phone and the step stubs
/// around it.
List<DistanceHour> healthDistanceHours({bool withRoute = true}) => [
  DistanceHour(
    hour: 7,
    routeM: withRoute ? 5120 : 0,
    stepM: withRoute ? 340 : 5460,
  ),
  const DistanceHour(hour: 18, routeM: 0, stepM: 620),
  const DistanceHour(hour: 19, routeM: 0, stepM: 1260),
];

/// The OpenPencil day total with the 30-day strip.
DistanceDay healthDistance({bool withRoute = true}) => DistanceDay(
  dayKey: healthDayKey,
  totalM: 7340,
  hourly: healthDistanceHours(withRoute: withRoute),
  strideM: 0.72,
  routeIds: withRoute ? const ['act_01J'] : const [],
  totals30: [
    for (var offset = 29; offset >= 0; offset--)
      DistanceDayTotal(
        dayKey: shiftDayKey(healthDayKey, -offset),
        m: 6120,
        classification: healthDistanceBand(29 - offset),
      ),
  ],
);

/// The day OpenPencil draws: 8.4 km, the route in hour 7 and 2.5 km from steps.
List<DistanceHour> healthOpenPencilDistanceHours({bool withRoute = true}) {
  if (!withRoute) {
    return [
      const DistanceHour(hour: 7, routeM: 0, stepM: 5200),
      const DistanceHour(hour: 8, routeM: 0, stepM: 700),
      for (var hour = 9; hour <= 21; hour++)
        DistanceHour(hour: hour, routeM: 0, stepM: hour == 21 ? 164 : 153),
    ];
  }
  return [
    const DistanceHour(hour: 6, routeM: 0, stepM: 166),
    const DistanceHour(hour: 7, routeM: 5900, stepM: 0),
    for (var hour = 8; hour <= 21; hour++)
      DistanceHour(hour: hour, routeM: 0, stepM: hour == 18 ? 176 : 166),
  ];
}

/// OpenPencil's Distance day with its 30-day strip.
DistanceDay healthOpenPencilDistance({bool withRoute = true}) => DistanceDay(
  dayKey: healthDayKey,
  totalM: withRoute ? 8400 : 7900,
  hourly: healthOpenPencilDistanceHours(withRoute: withRoute),
  strideM: 0.72,
  routeIds: withRoute ? const ['act_01J'] : const [],
  totals30: [
    for (var index = 0; index < 30; index++)
      DistanceDayTotal(
        dayKey: shiftDayKey(healthDayKey, index - 29),
        m: 6120,
        classification: healthDistanceBand(index),
      ),
  ],
);

/// The strip OpenPencil draws for the Distance row, oldest first.
DistanceDayBand healthDistanceBand(int index) {
  const pattern = [
    DistanceDayBand.usual,
    DistanceDayBand.long,
    DistanceDayBand.usual,
    DistanceDayBand.long,
    DistanceDayBand.long,
    DistanceDayBand.usual,
    DistanceDayBand.usual,
    DistanceDayBand.usual,
    DistanceDayBand.long,
    DistanceDayBand.long,
    DistanceDayBand.usual,
    DistanceDayBand.short,
    DistanceDayBand.usual,
    DistanceDayBand.long,
    DistanceDayBand.long,
    DistanceDayBand.long,
    DistanceDayBand.usual,
    DistanceDayBand.usual,
    DistanceDayBand.long,
    DistanceDayBand.usual,
    DistanceDayBand.usual,
    DistanceDayBand.long,
    DistanceDayBand.long,
    DistanceDayBand.long,
    DistanceDayBand.usual,
    DistanceDayBand.usual,
    DistanceDayBand.long,
    DistanceDayBand.long,
    DistanceDayBand.usual,
  ];
  return pattern[index % pattern.length];
}

/// The 07:10 to 07:52 Outdoor Running workout the route hour draws.
ActivityMetric healthRouteActivity() => ActivityMetric(
  kind: ActivityKind.workout,
  dayKey: healthDayKey,
  startedAt: healthIst(7, 10),
  endedAt: healthIst(7, 52),
  durationSec: 2520,
  sportType: 1,
  sportName: 'Outdoor Running',
  hasDetail: true,
  id: 'act_01J',
  distanceM: 5900,
);

/// The Nov 30 page's 30 day totals as the server sends them, only for the days
/// it has: three counted days in the week (Nov 25, 27 and 30), a day with zero
/// steps on Nov 28, and Nov 20, which only the month reaches.
StepsDay healthSparseStepsDay() => const StepsDay(
  dayKey: healthDayKey,
  goal: 10000,
  totals30: [
    StepsDayTotal(dayKey: '2026-11-20', steps: 12000),
    StepsDayTotal(dayKey: '2026-11-25', steps: 6000),
    StepsDayTotal(dayKey: '2026-11-27', steps: 9000),
    StepsDayTotal(dayKey: '2026-11-28', steps: 0),
    StepsDayTotal(dayKey: '2026-11-30', steps: 3000),
  ],
);

/// 11,240 steps as 24 hours, the count the step estimate was made from.
StepsDay healthStepsDay() => const StepsDay(
  dayKey: healthDayKey,
  hourly: [
    0,
    0,
    0,
    0,
    0,
    0,
    120,
    940,
    1180,
    610,
    320,
    860,
    1010,
    740,
    420,
    380,
    280,
    640,
    1300,
    980,
    1060,
    260,
    140,
    0,
  ],
);

class MockMetricSeriesService extends Mock implements MetricSeriesService {}

class MockRecoveryTimeSummaryService extends Mock
    implements RecoveryTimeSummaryService {}

DayNotes healthNotes(String? note, {String slot = EnergyController.noteSlot}) =>
    DayNotes(
      dayKey: healthDayKey,
      notes: note == null ? const {} : {slot: note},
    );

/// The night OpenPencil draws: 23:30 the evening before to 06:45, clipped to 00:00.
SleepSession healthSleep() => SleepSession(
  startedAt: healthIst(0, 0).subtract(const Duration(minutes: 30)),
  endedAt: healthIst(6, 45),
  score: 78,
  totalMins: 405,
  deepMins: 80,
  remMins: 100,
  lightMins: 225,
  wakeMins: 0,
  stagesTruncated: false,
);

/// The 30 morning weights OpenPencil's dot grid draws, oldest first.
const List<EnergyWakingBand?> _openPencilBands = [
  null,
  EnergyWakingBand.full,
  null,
  EnergyWakingBand.full,
  EnergyWakingBand.full,
  null,
  null,
  null,
  EnergyWakingBand.full,
  EnergyWakingBand.full,
  null,
  EnergyWakingBand.low,
  null,
  EnergyWakingBand.full,
  EnergyWakingBand.full,
  EnergyWakingBand.full,
  null,
  null,
  EnergyWakingBand.full,
  null,
  null,
  EnergyWakingBand.full,
  EnergyWakingBand.full,
  EnergyWakingBand.full,
  null,
  null,
  EnergyWakingBand.full,
  EnergyWakingBand.full,
  null,
  EnergyWakingBand.full,
];

const List<StepsDayBand?> _openPencilStepBands = [
  null,
  StepsDayBand.met,
  null,
  StepsDayBand.met,
  StepsDayBand.met,
  null,
  null,
  null,
  StepsDayBand.met,
  StepsDayBand.met,
  null,
  StepsDayBand.low,
  null,
  StepsDayBand.met,
  StepsDayBand.met,
  StepsDayBand.met,
  null,
  null,
  StepsDayBand.met,
  null,
  null,
  StepsDayBand.met,
  StepsDayBand.met,
  StepsDayBand.met,
  null,
  null,
  StepsDayBand.met,
  StepsDayBand.met,
  null,
  StepsDayBand.met,
];

List<EnergyWakingDay> _waking30(int todayValue) => [
  for (var index = 0; index < _openPencilBands.length; index++)
    EnergyWakingDay(
      dayKey: _dayKeyAt(index),
      value: index == _openPencilBands.length - 1
          ? todayValue
          : 60 + index % 30,
      classification: _openPencilBands[index],
    ),
];

List<StepsDayTotal> _totals30(int todaySteps) => [
  for (var index = 0; index < _openPencilStepBands.length; index++)
    StepsDayTotal(
      dayKey: _dayKeyAt(index),
      steps: index == _openPencilStepBands.length - 1
          ? todaySteps
          : 8000 + index,
      classification: _openPencilStepBands[index],
    ),
];

/// The [index]th day of the 30 ending on [healthDayKey].
String _dayKeyAt(int index) {
  final start = DateTime.utc(2026, 11, 1);
  final day = start.add(Duration(days: index));
  return '${day.year}-${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';
}

/// The curve OpenPencil draws: a rise through the night to the waking value, then a
/// straight fall to the value now.
List<EnergyPoint> _curve({
  required int waking,
  required int now,
  required int start,
  String dayKey = healthDayKey,
  String? endsAt = "18:20",
}) {
  final end = endsAt == null ? 24 * 60 : _minutes(endsAt);
  const wake = 6 * 60 + 45;
  final points = <EnergyPoint>[];
  for (var minute = 0; minute <= end; minute += 5) {
    final value = minute <= wake
        ? start + (waking - start) * minute / wake
        : waking + (now - waking) * (minute - wake) / (end - wake);
    points.add(
      EnergyPoint(
        ts: healthIstOn(dayKey, minute ~/ 60, minute % 60),
        value: value.round(),
      ),
    );
  }
  return points;
}

int _minutes(String clock) {
  final parts = clock.split(':');
  return int.parse(parts[0]) * 60 + int.parse(parts[1]);
}

/// Builds the Energy data for one OpenPencil state over mock services.
class EnergyFixture {
  EnergyFixture._({
    this.day,
    this.dayKey = healthDayKey,
    this.note,
    this.sleep,
    this.failing = false,
    this.pending = false,
    this.breakdown = false,
    this.offlineAt,
    this.notesFail = false,
    this.sleepFails = false,
  });

  /// 62 now, +54 refilled, −26 spent, woke at 88, curve to 18:20.
  factory EnergyFixture.dayCurve({
    String? note = "a good charge",
    int now = 62,
  }) => EnergyFixture._(
    day: EnergyDay(
      dayKey: healthDayKey,
      now: now,
      recharged: 54,
      drained: 26,
      series: _curve(waking: 88, now: now, start: 46),
      drainSplit: const EnergyDrainSplit(movement: 14, stress: 7, awake: 5),
      rechargeSplit: const EnergyRechargeSplit(sleep: 48, calmRest: 6),
      waking30: _waking30(88),
    ),
    note: note,
    sleep: healthSleep(),
  );

  /// 18 now, the low chip and the rest-early note.
  factory EnergyFixture.low({String? note = "rest early tonight"}) =>
      EnergyFixture._(
        dayKey: "2026-12-03",
        day: EnergyDay(
          dayKey: "2026-12-03",
          now: 18,
          recharged: 21,
          drained: 21,
          series: _curve(
            waking: 39,
            now: 18,
            start: 30,
            dayKey: "2026-12-03",
            endsAt: "18:00",
          ),
          drainSplit: const EnergyDrainSplit(movement: 8, stress: 9, awake: 4),
          rechargeSplit: const EnergyRechargeSplit(sleep: 18, calmRest: 3),
          waking30: _waking30(39),
        ),
        note: note,
        sleep: healthSleep(),
      );

  /// The day curve with the where-it-went sheet open.
  factory EnergyFixture.breakdown() {
    final fixture = EnergyFixture.dayCurve(note: null);
    return EnergyFixture._(
      day: fixture.day,
      sleep: fixture.sleep,
      breakdown: true,
    );
  }

  /// The first night: no number, no curve and no morning weights.
  factory EnergyFixture.firstNight() => EnergyFixture._(
    day: const EnergyDay(dayKey: healthDayKey, firstNight: true),
    note: null,
  );

  factory EnergyFixture.failed() => EnergyFixture._(failing: true);

  factory EnergyFixture.loading() => EnergyFixture._(pending: true);

  /// The saved copy from 09:40, with the frame's cached numbers.
  factory EnergyFixture.offline() {
    final fixture = EnergyFixture.dayCurve(note: null, now: 71);
    return EnergyFixture._(
      day: fixture.day,
      sleep: fixture.sleep,
      offlineAt: healthIst(9, 40),
    );
  }

  /// A failed note read on an otherwise loaded day.
  factory EnergyFixture.notesFail() {
    final fixture = EnergyFixture.dayCurve(note: null);
    return EnergyFixture._(
      day: fixture.day,
      sleep: fixture.sleep,
      notesFail: true,
    );
  }

  /// A failed sleep read on an otherwise loaded day.
  factory EnergyFixture.sleepFails() {
    final fixture = EnergyFixture.dayCurve();
    return EnergyFixture._(
      day: fixture.day,
      note: fixture.note,
      sleepFails: true,
    );
  }

  final EnergyDay? day;
  final String dayKey;
  final String? note;
  final SleepSession? sleep;
  final bool failing;
  final bool pending;
  final bool breakdown;
  final DateTime? offlineAt;
  final bool notesFail;
  final bool sleepFails;

  final MockEnergyService energy = MockEnergyService();
  final MockSleepService sleepService = MockSleepService();
  final MockNotesService notes = MockNotesService();
  final ConnectivityState connectivity = ConnectivityState();

  EnergyController put() {
    when(() => notes.fetchDay(any())).thenAnswer((_) async {
      if (notesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/notes',
        );
      }
      return healthNotes(note);
    });
    when(() => sleepService.fetchDay(any())).thenAnswer((_) async {
      if (sleepFails) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/sleep',
        );
      }
      return SleepDay(dayKey: dayKey, main: sleep);
    });
    if (pending) {
      when(
        () => energy.fetchDay(healthDayKey),
      ).thenAnswer((_) => Completer<EnergyDay>().future);
    } else if (failing) {
      when(() => energy.fetchDay(any())).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/energy',
        ),
      );
    } else {
      when(() => energy.fetchDay(any())).thenAnswer((_) async => day!);
    }
    final saved = offlineAt;
    if (saved != null) connectivity.markSavedCopy(saved);
    final controller = EnergyController(
      dayKey: dayKey,
      energy: energy,
      sleep: sleepService,
      notes: notes,
      connectivity: connectivity,
    );
    Get.put(controller);
    if (breakdown) controller.openBreakdown();
    return controller;
  }
}

/// Builds the Steps data for one OpenPencil state over mock services.
class StepsFixture {
  StepsFixture._({
    this.day,
    this.dayKey = healthDayKey,
    this.steps,
    this.note,
    this.failing = false,
    this.pending = false,
    this.offlineAt,
    this.notesFail = false,
  });

  /// 7,480 by 15:10, ahead of the 6,100 usual and under the 10,000 goal.
  factory StepsFixture.hourlyBars({
    String? note = "ahead of usual",
    int steps = 7480,
  }) => StepsFixture._(
    day: StepsDay(
      dayKey: healthDayKey,
      hourly: _hours({7: 6000, 8: 700, 12: 500}),
      goal: 10000,
      usualByNow: 6100,
      totals30: _totals30(steps),
      asOfAt: healthIst(15, 10),
    ),
    steps: steps,
    note: note,
  );

  /// 11,240 against the goal met at 18:32.
  factory StepsFixture.goalMet({String? note = 'an easy win'}) =>
      StepsFixture._(
        day: StepsDay(
          dayKey: healthDayKey,
          hourly: _hours({
            7: 6000,
            8: 700,
            12: 500,
            16: 280,
            17: 350,
            18: 2400,
            19: 700,
            20: 420,
            21: 280,
          }),
          goal: 10000,
          goalMetAt: healthIst(18, 32),
          usualByNow: 6100,
          totals30: _totals30(11240),
          asOfAt: healthIst(21, 30),
        ),
        steps: 11240,
        note: note,
      );

  /// 2,860 against the 6,100 usual by 15:10.
  factory StepsFixture.behindUsual({String? note = "a short walk helps"}) =>
      StepsFixture._(
        dayKey: "2026-12-03",
        day: StepsDay(
          dayKey: "2026-12-03",
          hourly: _hours({
            8: 244,
            9: 314,
            10: 419,
            11: 384,
            12: 605,
            13: 291,
            14: 326,
            15: 277,
          }),
          goal: 10000,
          usualByNow: 6100,
          totals30: _totals30(2860),
          asOfAt: healthIstOn("2026-12-03", 15, 10),
        ),
        steps: 2860,
        note: note,
      );

  /// A day with no steps recorded.
  factory StepsFixture.noSteps({String? note = 'strap off today?'}) =>
      StepsFixture._(
        day: const StepsDay(dayKey: healthDayKey),
        steps: 0,
        note: note,
      );

  factory StepsFixture.failed() => StepsFixture._(failing: true);

  factory StepsFixture.loading() => StepsFixture._(pending: true);

  /// The saved copy from 09:40, with the frame's cached numbers.
  factory StepsFixture.offline() {
    final fixture = StepsFixture.hourlyBars(note: null, steps: 6130);
    return StepsFixture._(
      day: fixture.day,
      steps: fixture.steps,
      offlineAt: healthIst(9, 40),
    );
  }

  /// A failed note read on an otherwise loaded day.
  factory StepsFixture.notesFail() {
    final fixture = StepsFixture.hourlyBars(note: null);
    return StepsFixture._(
      day: fixture.day,
      steps: fixture.steps,
      notesFail: true,
    );
  }

  final StepsDay? day;
  final String dayKey;
  final int? steps;
  final String? note;
  final bool failing;
  final bool pending;
  final DateTime? offlineAt;
  final bool notesFail;

  final MockDailyMetricsService metrics = MockDailyMetricsService();
  final MockStepsService stepsService = MockStepsService();
  final MockNotesService notes = MockNotesService();
  final ConnectivityState connectivity = ConnectivityState();

  StepsController put() {
    when(() => notes.fetchDay(any())).thenAnswer((_) async {
      if (notesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/notes',
        );
      }
      return healthNotes(note, slot: StepsController.noteSlot);
    });
    when(
      () => metrics.fetchDay(any()),
    ).thenAnswer((_) async => DayMetric(dayKey: dayKey, steps: steps));
    if (pending) {
      when(
        () => stepsService.fetchDay(dayKey),
      ).thenAnswer((_) => Completer<StepsDay>().future);
    } else if (failing) {
      when(() => stepsService.fetchDay(any())).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/steps',
        ),
      );
    } else {
      when(() => stepsService.fetchDay(any())).thenAnswer((_) async => day!);
    }
    final saved = offlineAt;
    if (saved != null) connectivity.markSavedCopy(saved);
    final controller = StepsController(
      dayKey: dayKey,
      metrics: metrics,
      steps: stepsService,
      notes: notes,
      connectivity: connectivity,
    );
    Get.put(controller);
    return controller;
  }
}

/// Builds the On your feet data for one OpenPencil state over mock services.
class OnYourFeetFixture {
  OnYourFeetFixture._({
    this.day,
    this.note,
    this.failing = false,
    this.pending = false,
    this.notesFail = false,
  });

  /// The loaded frame: 9h 40m on feet, longest sit 2h 15m from 14:00.
  factory OnYourFeetFixture.loaded({String? note}) => OnYourFeetFixture._(
    day: OnYourFeetDay(
      dayKey: healthDayKey,
      totals: OnYourFeetTotals(
        walkMin: 130,
        standMin: 438,
        runMin: 12,
        sitMin: 365,
        onFeetMin: 580,
        longestSitMin: 135,
        longestSitStartedAt: healthIst(14, 0),
      ),
      coverage: const OnYourFeetCoverage(recordedMin: 945),
      hourly: _loadedHours,
    ),
    note: note,
  );

  /// The long sitting frame: 6h 05m on feet, longest sit 3h 40m from 13:00.
  factory OnYourFeetFixture.longSittingDay({String? note = 'move a little'}) =>
      OnYourFeetFixture._(
        day: OnYourFeetDay(
          dayKey: healthDayKey,
          totals: OnYourFeetTotals(
            walkMin: 80,
            standMin: 285,
            runMin: 0,
            sitMin: 570,
            onFeetMin: 365,
            longestSitMin: 220,
            longestSitStartedAt: healthIst(13, 0),
            longSit: true,
          ),
          coverage: const OnYourFeetCoverage(recordedMin: 935),
          hourly: _longSittingHours,
        ),
        note: note,
      );

  /// The strap off frame: 8h 10m on feet and the 13:00 to 16:00 gap.
  factory OnYourFeetFixture.strapOff({String? note}) => OnYourFeetFixture._(
    day: OnYourFeetDay(
      dayKey: healthDayKey,
      totals: const OnYourFeetTotals(
        walkMin: 130,
        standMin: 348,
        runMin: 12,
        sitMin: 305,
        onFeetMin: 490,
      ),
      coverage: const OnYourFeetCoverage(recordedMin: 795, offWristMin: 180),
      offWrist: [
        OnYourFeetOffWrist(
          startedAt: healthIst(13, 0),
          endedAt: healthIst(16, 0),
        ),
      ],
      hourly: _strapOffHours,
    ),
    note: note,
  );

  /// The empty frame: nothing classified.
  factory OnYourFeetFixture.noData({String? note}) => OnYourFeetFixture._(
    day: const OnYourFeetDay(
      dayKey: healthDayKey,
      coverage: OnYourFeetCoverage(),
    ),
    note: note,
  );

  factory OnYourFeetFixture.failed() => OnYourFeetFixture._(failing: true);

  factory OnYourFeetFixture.loading() => OnYourFeetFixture._(pending: true);

  /// A failed note read on an otherwise loaded day.
  factory OnYourFeetFixture.notesFail() =>
      OnYourFeetFixture._(day: OnYourFeetFixture.loaded().day, notesFail: true);

  final OnYourFeetDay? day;
  final String? note;
  final bool failing;
  final bool pending;
  final bool notesFail;

  final MockHealthMetricsService metrics = MockHealthMetricsService();
  final MockNotesService notes = MockNotesService();

  OnYourFeetController put() {
    when(() => notes.fetchDay(any())).thenAnswer((_) async {
      if (notesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/notes',
        );
      }
      return healthNotes(note, slot: OnYourFeetController.noteSlot);
    });
    if (pending) {
      when(
        () => metrics.fetchOnYourFeet(healthDayKey),
      ).thenAnswer((_) => Completer<OnYourFeetDay>().future);
    } else if (failing) {
      when(() => metrics.fetchOnYourFeet(any())).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/on-your-feet',
        ),
      );
    } else {
      when(() => metrics.fetchOnYourFeet(any())).thenAnswer((_) async => day!);
    }
    final controller = OnYourFeetController(
      dayKey: healthDayKey,
      metrics: metrics,
      notes: notes,
    );
    Get.put(controller);
    return controller;
  }
}

OnYourFeetHour _oyfHour(
  int hour, {
  int run = 0,
  int walk = 0,
  int stand = 0,
  int sit = 0,
}) => OnYourFeetHour(
  hour: hour,
  runMin: run,
  walkMin: walk,
  standMin: stand,
  sitMin: sit,
);

/// The loaded frame's hourly stacks, read from OpenPencil's bar heights.
final List<OnYourFeetHour> _loadedHours = [
  _oyfHour(0),
  _oyfHour(1),
  _oyfHour(2),
  _oyfHour(3),
  _oyfHour(4),
  _oyfHour(5),
  _oyfHour(6, walk: 6, stand: 6, sit: 4),
  _oyfHour(7, run: 7, walk: 10, stand: 22, sit: 16),
  _oyfHour(8, walk: 14, stand: 30, sit: 15),
  _oyfHour(9, walk: 6, stand: 36, sit: 16),
  _oyfHour(10, walk: 4, stand: 38, sit: 16),
  _oyfHour(11, walk: 8, stand: 32, sit: 18),
  _oyfHour(12, walk: 16, stand: 32, sit: 10),
  _oyfHour(13, walk: 10, stand: 34, sit: 14),
  _oyfHour(14, sit: 60),
  _oyfHour(15, sit: 60),
  _oyfHour(16, walk: 10, stand: 40, sit: 15),
  _oyfHour(17, run: 5, walk: 18, stand: 22, sit: 12),
  _oyfHour(18, walk: 12, stand: 28, sit: 18),
  _oyfHour(19, walk: 8, stand: 32, sit: 18),
  _oyfHour(20, walk: 6, stand: 26, sit: 26),
  _oyfHour(21, walk: 4, stand: 22, sit: 30),
  _oyfHour(22, walk: 2, stand: 20, sit: 34),
  _oyfHour(23),
];

/// The long sitting frame's hourly stacks, read from OpenPencil's bar heights.
final List<OnYourFeetHour> _longSittingHours = [
  _oyfHour(0),
  _oyfHour(1),
  _oyfHour(2),
  _oyfHour(3),
  _oyfHour(4),
  _oyfHour(5),
  _oyfHour(6, walk: 9, stand: 16, sit: 28),
  _oyfHour(7, walk: 2, stand: 15, sit: 37),
  _oyfHour(8, walk: 2, stand: 10, sit: 42),
  _oyfHour(9, walk: 2, stand: 10, sit: 42),
  _oyfHour(10, walk: 2, stand: 10, sit: 42),
  _oyfHour(11, walk: 2, stand: 10, sit: 37),
  _oyfHour(12, walk: 9, stand: 12, sit: 33),
  _oyfHour(13, walk: 2, stand: 10, sit: 42),
  _oyfHour(14, walk: 2, stand: 10, sit: 42),
  _oyfHour(15, walk: 2, stand: 10, sit: 42),
  _oyfHour(16, walk: 9, stand: 7, sit: 37),
  _oyfHour(17, walk: 2, stand: 15, sit: 37),
  _oyfHour(18, walk: 9, stand: 16, sit: 28),
  _oyfHour(19, walk: 9, stand: 16, sit: 28),
  _oyfHour(20, walk: 9, stand: 33, sit: 14),
  _oyfHour(21, walk: 2, stand: 37),
  _oyfHour(22, stand: 24),
  _oyfHour(23),
];

/// The strap off frame's hourly stacks, read from OpenPencil's bar heights.
final List<OnYourFeetHour> _strapOffHours = [
  _oyfHour(0),
  _oyfHour(1),
  _oyfHour(2),
  _oyfHour(3),
  _oyfHour(4),
  _oyfHour(5),
  _oyfHour(6, walk: 9, stand: 22, sit: 24),
  _oyfHour(7, run: 11, walk: 14, stand: 3, sit: 28),
  _oyfHour(8, walk: 5, stand: 26, sit: 24),
  _oyfHour(9, walk: 5, stand: 26, sit: 24),
  _oyfHour(10, walk: 5, stand: 26, sit: 24),
  _oyfHour(11, walk: 9, stand: 22, sit: 24),
  _oyfHour(12, walk: 9, stand: 22, sit: 24),
  _oyfHour(13),
  _oyfHour(14),
  _oyfHour(15),
  _oyfHour(16, walk: 19, stand: 22, sit: 14),
  _oyfHour(17, walk: 14, stand: 19, sit: 24),
  _oyfHour(18, walk: 14, stand: 19, sit: 24),
  _oyfHour(19, walk: 5, stand: 28, sit: 14),
  _oyfHour(20, walk: 5, stand: 28, sit: 19),
  _oyfHour(21, walk: 5, stand: 30, sit: 14),
  _oyfHour(22, walk: 5, stand: 31, sit: 9),
  _oyfHour(23),
];

List<int> _hours(Map<int, int> values) => [
  for (var hour = 0; hour < 24; hour++) values[hour] ?? 0,
];

/// The seven day keys ending on [healthDayKey], oldest first.
List<String> _lastSevenDays() => [
  for (var offset = 6; offset >= 0; offset--) _dayKeyAt(29 - offset),
];

/// The 30 day bands OpenPencil draws on the two week rows, oldest first.
const List<String> _openPencilHealthBands = [
  'close',
  'met',
  'close',
  'met',
  'met',
  'close',
  'close',
  'close',
  'met',
  'met',
  'close',
  'low',
  'close',
  'met',
  'met',
  'met',
  'close',
  'close',
  'met',
  'close',
  'close',
  'met',
  'met',
  'met',
  'close',
  'close',
  'met',
  'met',
  'close',
  // The day the page shows; the controller draws it as the haloed dot.
  'met',
];

List<HeartPointsDayTotal> _heartTotals30() => [
  for (var index = 0; index < _openPencilHealthBands.length; index++)
    HeartPointsDayTotal(
      dayKey: _dayKeyAt(index),
      total7: switch (_openPencilHealthBands[index]) {
        'met' => 104,
        'low' => 64,
        _ => 88,
      },
    ),
];

List<HeartPointsPerDay> _heartDays7(List<int> points) {
  final days = _lastSevenDays();
  return [
    for (var index = 0; index < days.length; index++)
      HeartPointsPerDay(dayKey: days[index], points: points[index]),
  ];
}

/// The week OpenPencil draws: 86 of 100, 14 to go, four sources, seven bars.
HeartPointsDay _heartDay() => HeartPointsDay(
  dayKey: healthDayKey,
  points: 12,
  total7: 86,
  aim: 100,
  sources: const [
    HeartPointsSource(
      kind: 'workout',
      label: 'Outdoor Running',
      points: 38,
      refId: 'act_01J',
    ),
    HeartPointsSource(kind: 'walking', label: 'Walking', points: 21),
    HeartPointsSource(
      kind: 'workout',
      label: 'Yoga',
      points: 9,
      refId: 'act_02J',
    ),
    HeartPointsSource(kind: 'everyday', label: 'Everyday', points: 18),
  ],
  days7: _heartDays7(const [12, 0, 18, 9, 14, 21, 12]),
  series30: _heartTotals30(),
);

/// Builds the Heart points data for one OpenPencil state over mock services.
class HeartPointsFixture {
  HeartPointsFixture._({
    this.day,
    this.note,
    this.failing = false,
    this.pending = false,
    this.offlineAt,
    this.notesFail = false,
    this.sourcesOpen = false,
  });

  factory HeartPointsFixture.sevenDayTotal({String? note = 'nearly there'}) =>
      HeartPointsFixture._(day: _heartDay(), note: note);

  /// The same week with the sources sheet open.
  factory HeartPointsFixture.detail({String? note = 'nearly there'}) =>
      HeartPointsFixture._(day: _heartDay(), note: note, sourcesOpen: true);

  /// No points in the last seven days.
  factory HeartPointsFixture.noneYet({String? note = 'a brisk walk counts'}) =>
      HeartPointsFixture._(
        day: const HeartPointsDay(
          dayKey: healthDayKey,
          points: 0,
          total7: 0,
          aim: 100,
        ),
        note: note,
      );

  factory HeartPointsFixture.failed() => HeartPointsFixture._(failing: true);

  factory HeartPointsFixture.loading() => HeartPointsFixture._(pending: true);

  /// The saved copy from 09:40: 74 of 100 with 26 to go.
  factory HeartPointsFixture.offline() => HeartPointsFixture._(
    day: HeartPointsDay(
      dayKey: healthDayKey,
      points: 6,
      total7: 74,
      aim: 100,
      days7: _heartDays7(const [8, 10, 6, 12, 9, 23, 6]),
      series30: _heartTotals30(),
    ),
    offlineAt: healthIst(9, 40),
  );

  /// A failed note read on an otherwise loaded week.
  factory HeartPointsFixture.notesFail() =>
      HeartPointsFixture._(day: _heartDay(), notesFail: true);

  final HeartPointsDay? day;
  final String dayKey = healthDayKey;
  final String? note;
  final bool failing;
  final bool pending;
  final DateTime? offlineAt;
  final bool notesFail;
  final bool sourcesOpen;

  final MockHealthMetricsService metrics = MockHealthMetricsService();
  final MockNotesService notes = MockNotesService();
  final ConnectivityState connectivity = ConnectivityState();

  HeartPointsController put() {
    when(() => notes.fetchDay(any())).thenAnswer((_) async {
      if (notesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/notes',
        );
      }
      return healthNotes(note, slot: HeartPointsController.noteSlot);
    });
    if (pending) {
      when(
        () => metrics.fetchHeartPoints(dayKey),
      ).thenAnswer((_) => Completer<HeartPointsDay>().future);
    } else if (failing) {
      when(() => metrics.fetchHeartPoints(any())).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: HealthMetricsService.heartPointsPath,
        ),
      );
    } else {
      when(() => metrics.fetchHeartPoints(any())).thenAnswer((_) async => day!);
    }
    final saved = offlineAt;
    if (saved != null) connectivity.markSavedCopy(saved);
    final controller = HeartPointsController(
      dayKey: dayKey,
      metrics: metrics,
      notes: notes,
      connectivity: connectivity,
    );
    Get.put(controller);
    if (sourcesOpen) controller.openSources();
    return controller;
  }
}

List<ActiveMinutesDayTotal> _activeTotals30() => [
  for (var index = 0; index < _openPencilHealthBands.length; index++)
    ActiveMinutesDayTotal(
      dayKey: _dayKeyAt(index),
      total7: switch (_openPencilHealthBands[index]) {
        'met' => 164,
        'low' => 96,
        _ => 132,
      },
    ),
];

List<ActiveMinutesDaySplit> _activeDays7(List<(int, int)> minutes) {
  final days = _lastSevenDays();
  return [
    for (var index = 0; index < days.length; index++)
      ActiveMinutesDaySplit(
        dayKey: days[index],
        moderate: minutes[index].$1,
        vigorous: minutes[index].$2,
      ),
  ];
}

/// The week OpenPencil draws at or above the aim: 164 of 150, met on the Sunday
/// before the frame's day.
const List<(int, int)> _openPencilMinuteWeek = [
  (18, 0),
  (12, 6),
  (10, 4),
  (8, 4),
  (13, 7),
  (21, 8),
  (11, 8),
];

/// The week OpenPencil draws below the aim: 118 of 150, 32 to go.
const List<(int, int)> _steadyMinuteWeek = [
  (12, 0),
  (14, 7),
  (0, 0),
  (9, 5),
  (16, 0),
  (12, 9),
  (12, 10),
];

/// Builds the Active minutes data for one OpenPencil state over mock services.
class ActiveMinutesFixture {
  ActiveMinutesFixture._({
    this.day,
    this.note,
    this.failing = false,
    this.pending = false,
    this.period = ActiveMinutesPeriod.week,
    this.offlineAt,
    this.notesFail = false,
  });

  /// 118 of 150 with 32 to go and no met day.
  factory ActiveMinutesFixture.weekVs150({String? note = 'steady week'}) =>
      ActiveMinutesFixture._(
        day: _activeWeek(_steadyMinuteWeek, total7: 118),
        note: note,
      );

  /// 164 of 150, met on the Sunday before the frame's day.
  factory ActiveMinutesFixture.aimMet({String? note = 'met this week'}) =>
      ActiveMinutesFixture._(
        day: _activeWeek(
          _openPencilMinuteWeek,
          total7: 164,
          aimMetOn: '2026-11-29',
        ),
        note: note,
      );

  /// 32 minutes in the selected day, 14 brisk, 9 hard, 12 from heart rate.
  factory ActiveMinutesFixture.dayDetail({String? note = 'the run did most'}) =>
      ActiveMinutesFixture._(
        day: ActiveMinutesDay(
          dayKey: healthDayKey,
          moderate: 14,
          vigorous: 9,
          hourly: const [
            ActiveMinutesHour(hour: 7, moderate: 9, vigorous: 13),
            ActiveMinutesHour(hour: 18, moderate: 12, vigorous: 0),
          ],
          total7: 164,
          aim: 150,
          fromHrMin: 12,
          aimMetOn: '2026-11-29',
          days7: _activeDays7(_openPencilMinuteWeek),
          series30: _activeTotals30(),
        ),
        note: note,
        period: ActiveMinutesPeriod.day,
      );

  factory ActiveMinutesFixture.failed() =>
      ActiveMinutesFixture._(failing: true);

  factory ActiveMinutesFixture.loading() =>
      ActiveMinutesFixture._(pending: true);

  /// The saved copy from 09:40: 109 of 150 with 41 to go.
  factory ActiveMinutesFixture.offline() => ActiveMinutesFixture._(
    day: _activeWeek(_steadyMinuteWeek, total7: 109),
    offlineAt: healthIst(9, 40),
  );

  /// A failed note read on an otherwise loaded week.
  factory ActiveMinutesFixture.notesFail() => ActiveMinutesFixture._(
    day: _activeWeek(_steadyMinuteWeek, total7: 118),
    notesFail: true,
  );

  final ActiveMinutesDay? day;
  final String dayKey = healthDayKey;
  final String? note;
  final bool failing;
  final bool pending;
  final ActiveMinutesPeriod period;
  final DateTime? offlineAt;
  final bool notesFail;

  final MockHealthMetricsService metrics = MockHealthMetricsService();
  final MockNotesService notes = MockNotesService();
  final ConnectivityState connectivity = ConnectivityState();

  ActiveMinutesController put() {
    when(() => notes.fetchDay(any())).thenAnswer((_) async {
      if (notesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/notes',
        );
      }
      return healthNotes(note, slot: ActiveMinutesController.noteSlot);
    });
    if (pending) {
      when(
        () => metrics.fetchActiveMinutes(dayKey),
      ).thenAnswer((_) => Completer<ActiveMinutesDay>().future);
    } else if (failing) {
      when(() => metrics.fetchActiveMinutes(any())).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: HealthMetricsService.activeMinutesPath,
        ),
      );
    } else {
      when(
        () => metrics.fetchActiveMinutes(any()),
      ).thenAnswer((_) async => day!);
    }
    final saved = offlineAt;
    if (saved != null) connectivity.markSavedCopy(saved);
    final controller = ActiveMinutesController(
      dayKey: dayKey,
      metrics: metrics,
      notes: notes,
      connectivity: connectivity,
    );
    Get.put(controller);
    if (period != ActiveMinutesPeriod.week) controller.selectPeriod(period);
    return controller;
  }
}

ActiveMinutesDay _activeWeek(
  List<(int, int)> days, {
  required int total7,
  String? aimMetOn,
}) => ActiveMinutesDay(
  dayKey: healthDayKey,
  moderate: days.last.$1,
  vigorous: days.last.$2,
  hourly: [
    ActiveMinutesHour(hour: 7, moderate: days.last.$1, vigorous: days.last.$2),
  ],
  total7: total7,
  aim: 150,
  aimMetOn: aimMetOn,
  days7: _activeDays7(days),
  series30: _activeTotals30(),
);

List<FloorsDayTotal> _floorTotals30(int todayFloors, {String? todayBand}) => [
  for (var index = 0; index < _openPencilHealthBands.length; index++)
    FloorsDayTotal(
      dayKey: _dayKeyAt(index),
      floors: index == _openPencilHealthBands.length - 1
          ? todayFloors
          : 2 + index % 9,
      classification: index == _openPencilHealthBands.length - 1
          ? todayBand ?? _openPencilHealthBands[index]
          : _openPencilHealthBands[index],
    ),
];

List<FloorsHour> _floorHours(Map<int, int> values) => [
  for (var hour = 0; hour < 24; hour++)
    FloorsHour(hour: hour, floors: values[hour] ?? 0),
];

/// Builds the Floors data for one OpenPencil state over mock services.
class FloorsFixture {
  FloorsFixture._({
    this.day,
    this.note,
    this.failing = false,
    this.pending = false,
    this.notesFail = false,
  });

  /// 12 against the goal of 10, met at 09:42 and recorded to 15:10.
  factory FloorsFixture.loaded({String? note}) => FloorsFixture._(
    day: FloorsDay(
      dayKey: healthDayKey,
      total: 12,
      goal: 10,
      goalMetAt: healthIst(9, 42),
      asOfAt: healthIst(15, 10),
      hourly: _floorHours({6: 1, 7: 3, 8: 2, 9: 1, 12: 1, 17: 2, 18: 1, 19: 1}),
      totals30: _floorTotals30(12),
    ),
    note: note,
  );

  /// A recorded day with no floors.
  factory FloorsFixture.flatDay({String? note = 'flat day'}) => FloorsFixture._(
    day: FloorsDay(
      dayKey: healthDayKey,
      total: 0,
      goal: 10,
      asOfAt: healthIst(15, 10),
      hourly: _floorHours({}),
      totals30: _floorTotals30(0, todayBand: 'low'),
    ),
    note: note,
  );

  /// The strap has never supplied floors.
  factory FloorsFixture.neverCounted() =>
      FloorsFixture._(day: const FloorsDay(dayKey: healthDayKey));

  factory FloorsFixture.failed({String? note = 'cloud is quiet'}) =>
      FloorsFixture._(failing: true, note: note);

  factory FloorsFixture.loading() => FloorsFixture._(pending: true);

  /// A failed note read on an otherwise loaded day.
  factory FloorsFixture.notesFail() {
    final fixture = FloorsFixture.loaded();
    return FloorsFixture._(day: fixture.day, notesFail: true);
  }

  final FloorsDay? day;
  final String? note;
  final bool failing;
  final bool pending;
  final bool notesFail;

  /// The day every Floors frame draws.
  String get dayKey => healthDayKey;

  final MockHealthMetricsService health = MockHealthMetricsService();
  final MockNotesService notes = MockNotesService();

  FloorsController put() {
    when(() => notes.fetchDay(any())).thenAnswer((_) async {
      if (notesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/notes',
        );
      }
      return healthNotes(note, slot: FloorsController.noteSlot);
    });
    if (pending) {
      when(
        () => health.fetchFloors(dayKey),
      ).thenAnswer((_) => Completer<FloorsDay>().future);
    } else if (failing) {
      when(() => health.fetchFloors(any())).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/floors',
        ),
      );
    } else {
      when(() => health.fetchFloors(any())).thenAnswer((_) async => day!);
    }
    final controller = FloorsController(
      dayKey: dayKey,
      health: health,
      notes: notes,
    );
    Get.put(controller);
    return controller;
  }
}

/// The seven nights OpenPencil's chart draws, newest last, ending on [healthDayKey]:
/// 22:59 to 23:55 the evening before, up between 06:39 and 07:11.
List<RegularityNight> _regularityNights({int count = 7}) {
  const onsets = [
    '22:59',
    '23:10',
    '23:55',
    '23:41',
    '23:21',
    '22:51',
    '23:05',
  ];
  const wakes = ['06:44', '06:55', '07:11', '06:52', '06:41', '06:39', '06:50'];
  return [
    for (var offset = count - 1; offset >= 0; offset--)
      RegularityNight(
        dayKey: shiftDayKey(healthDayKey, -offset),
        onset: onsets[offset % onsets.length],
        wake: wakes[offset % wakes.length],
        score: 78 - (count - 1 - offset),
      ),
  ];
}

/// One night of the 30-night strip per day, oldest first: OpenPencil's own mix of
/// regular, fair and irregular scores, 70 and up being regular.
List<RegularityNightScore> _regularitySeries(int count) => _seriesFrom(
  healthDayKey,
  count >= 30 ? _openPencilScores : List<int>.filled(count, 78),
);

/// The yearly regularity trend ending on [healthDayKey]: [weeks] weekly
/// averages, oldest first, scoring 60 plus the week's position, with no
/// average for the weeks in [gaps].
YearTrend healthRegularityTrend(int weeks, {Set<int> gaps = const {}}) =>
    YearTrend(
      metricId: 'regularity',
      range: 'year',
      fromDayKey: shiftDayKey(healthDayKey, -7 * weeks + 1),
      toDayKey: healthDayKey,
      counts: const YearTrendCounts(),
      points: [
        for (var week = 0; week < weeks; week++)
          YearTrendPoint(
            weekStart: shiftDayKey(healthDayKey, -7 * (weeks - 1 - week)),
            avg: gaps.contains(week) ? null : 60.0 + week,
            daysWithData: gaps.contains(week) ? 0 : 7,
          ),
      ],
    );

/// A strip of [scores] (oldest first) ending on [dayKey].
List<RegularityNightScore> _seriesFrom(String dayKey, List<int> scores) => [
  for (var index = 0; index < scores.length; index++)
    RegularityNightScore(
      dayKey: shiftDayKey(dayKey, index - scores.length + 1),
      score: scores[index],
    ),
];

/// The 30 cells of OpenPencil's index frame, oldest first: 78 regular, 52 fair and
/// 41 irregular.
const List<int> _openPencilScores = [
  52, 78, 52, 78, 78, 52, 52, 52, 78, 78, //
  52, 41, 52, 78, 78, 78, 52, 52, 78, 52, //
  52, 78, 78, 78, 52, 52, 78, 78, 52, 78, //
];

/// The day the irregular frame ends on: a Thursday, as its labels read.
const String _irregularDayKey = '2026-12-10';

/// The nights OpenPencil's irregular frame draws, newest first: the second half of
/// the week moves by hours.
List<RegularityNight> _irregularNights() {
  const onsets = [
    '00:47',
    '21:50',
    '00:47',
    '02:10',
    '22:31',
    '01:20',
    '23:10',
  ];
  const wakes = ['06:50', '06:11', '08:30', '09:00', '06:49', '08:40', '06:50'];
  return [
    for (var offset = 6; offset >= 0; offset--)
      RegularityNight(
        dayKey: shiftDayKey(_irregularDayKey, -offset),
        onset: onsets[offset],
        wake: wakes[offset],
        score: 41,
      ),
  ];
}

/// The 30 cells of OpenPencil's irregular frame, oldest first.
const List<int> _irregularScores = [
  52, 78, 52, 78, 78, 52, 52, 52, 78, 78, //
  52, 41, 52, 78, 52, 52, 52, 41, 52, 41, //
  52, 41, 52, 41, 52, 52, 41, 41, 41, 78, //
];

/// Builds the Regularity data for one OpenPencil state over mock services.
class RegularityFixture {
  RegularityFixture._({
    this.day,
    this.dayKey = healthDayKey,
    this.note,
    this.failing = false,
    this.pending = false,
    this.offlineAt,
    this.notesFail = false,
  });

  /// 84, the regular band, with the frame's usual times.
  factory RegularityFixture.index({String? note = 'steady bedtimes'}) =>
      RegularityFixture._(
        day: RegularityDay(
          dayKey: healthDayKey,
          index: 84,
          nightsUsed: 28,
          minNights: 5,
          usual: const RegularityUsual(onset: '23:05', wake: '06:50'),
          nights: _regularityNights(),
          series30: _regularitySeries(30),
        ),
        note: note,
      );

  /// 41, the irregular band, with the night that moved.
  factory RegularityFixture.irregular({String? note = 'bedtime moved 3h'}) =>
      RegularityFixture._(
        dayKey: _irregularDayKey,
        day: RegularityDay(
          dayKey: _irregularDayKey,
          index: 41,
          nightsUsed: 28,
          minNights: 5,
          usual: const RegularityUsual(onset: '23:05', wake: '06:50'),
          nights: _irregularNights(),
          series30: _seriesFrom(_irregularDayKey, _irregularScores),
        ),
        note: note,
      );

  /// 3 of 5 nights: no index yet.
  factory RegularityFixture.notEnoughNights({
    String? note = 'learning your rhythm',
  }) => RegularityFixture._(
    day: RegularityDay(
      dayKey: healthDayKey,
      nightsUsed: 3,
      minNights: 5,
      usual: const RegularityUsual(onset: '23:05', wake: '06:50'),
      nights: _regularityNights(count: 3),
      series30: _regularitySeries(3),
    ),
    note: note,
  );

  factory RegularityFixture.failed() => RegularityFixture._(failing: true);

  factory RegularityFixture.loading() => RegularityFixture._(pending: true);

  /// The saved copy from 09:40, with the frame's 84.
  factory RegularityFixture.offline() {
    final fixture = RegularityFixture.index(note: null);
    return RegularityFixture._(day: fixture.day, offlineAt: healthIst(9, 40));
  }

  /// A failed note read on an otherwise loaded day.
  factory RegularityFixture.notesFail() {
    final fixture = RegularityFixture.index(note: null);
    return RegularityFixture._(day: fixture.day, notesFail: true);
  }

  final RegularityDay? day;
  final String dayKey;
  final String? note;
  final bool failing;
  final bool pending;
  final DateTime? offlineAt;
  final bool notesFail;

  final MockHealthMetricsService health = MockHealthMetricsService();
  final MockMetricSeriesService series = MockMetricSeriesService();
  final MockNotesService notes = MockNotesService();
  final ConnectivityState connectivity = ConnectivityState();

  RegularityController put() {
    when(() => notes.fetchDay(any())).thenAnswer((_) async {
      if (notesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/notes',
        );
      }
      return healthNotes(note, slot: RegularityController.noteSlot);
    });
    if (pending) {
      when(
        () => health.fetchRegularity(dayKey),
      ).thenAnswer((_) => Completer<RegularityDay>().future);
    } else if (failing) {
      when(() => health.fetchRegularity(any())).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/regularity',
        ),
      );
    } else {
      when(() => health.fetchRegularity(any())).thenAnswer((_) async => day!);
    }
    final saved = offlineAt;
    if (saved != null) connectivity.markSavedCopy(saved);
    final controller = RegularityController(
      dayKey: dayKey,
      healthMetrics: health,
      series: series,
      notes: notes,
      connectivity: connectivity,
    );
    Get.put(controller);
    return controller;
  }
}

/// The four overnight signals OpenPencil draws, all inside their bands.
List<YourNormalSignal> _openPencilSignals() => const [
  YourNormalSignal(
    id: 'hrv',
    label: 'HRV',
    today: 52,
    low: 38,
    high: 58,
    previousLow: 41,
    previousHigh: 60,
    nightsCounted: 28,
    partialNights: 2,
  ),
  YourNormalSignal(
    id: 'rhr',
    label: 'Resting HR',
    today: 54,
    low: 51,
    high: 58,
    previousLow: 50,
    previousHigh: 59,
    nightsCounted: 28,
  ),
  YourNormalSignal(
    id: 'breath',
    label: 'Breath',
    today: 14.2,
    low: 13.4,
    high: 15.0,
    previousLow: 13.2,
    previousHigh: 15.1,
    nightsCounted: 28,
    partialNights: 1,
  ),
  YourNormalSignal(
    id: 'temp',
    label: 'Temp',
    today: 0.1,
    low: -0.3,
    high: 0.3,
    previousLow: -0.32,
    previousHigh: 0.38,
    nightsCounted: 28,
  ),
];

/// The month trend the opened range draws.
MetricTrendSummary monthTrend({
  String from = '2026-11-01',
  String to = healthDayKey,
}) => MetricTrendSummary(
  fromDayKey: from,
  toDayKey: to,
  today: 52,
  average: 50,
  min: 38,
  max: 58,
  daysWithData: 30,
  dailyValues: [
    for (var index = 0; index < 30; index++) (40 + index % 15).toDouble(),
  ],
);

/// Builds the Your normal data for one OpenPencil state over mock services.
class YourNormalFixture {
  YourNormalFixture._({
    this.data,
    this.failing = false,
    this.pending = false,
    this.offlineAt,
    this.trendFails = false,
    this.expandId,
  });

  /// The settled bands: 4 of 4 inside, the 30-night grid shared.
  factory YourNormalFixture.ranges() => YourNormalFixture._(
    data: YourNormal(
      dayKey: healthDayKey,
      baseline: const YourNormalBaseline(nights: 14, of: 14),
      signals: _openPencilSignals(),
    ),
  );

  /// 9 of 14 nights: the partial bands and the learning chip.
  factory YourNormalFixture.buildingBaseline() => YourNormalFixture._(
    data: YourNormal(
      dayKey: healthDayKey,
      baseline: const YourNormalBaseline(nights: 9, of: 14),
      signals: _openPencilSignals(),
    ),
  );

  /// The saved copy from 09:40 with the settled bands open.
  factory YourNormalFixture.offline() => YourNormalFixture._(
    data: YourNormal(
      dayKey: healthDayKey,
      baseline: const YourNormalBaseline(nights: 14, of: 14),
      signals: _openPencilSignals(),
    ),
    offlineAt: healthIst(9, 40),
  );

  /// The settled bands with the HRV chart open, as a tap on its row leaves
  /// them.
  factory YourNormalFixture.rangeExpanded() {
    final fixture = YourNormalFixture.ranges();
    return YourNormalFixture._(data: fixture.data, expandId: 'hrv');
  }

  factory YourNormalFixture.failed() => YourNormalFixture._(failing: true);

  factory YourNormalFixture.loading() => YourNormalFixture._(pending: true);

  /// The settled bands with a chart read that fails.
  factory YourNormalFixture.trendFails() {
    final fixture = YourNormalFixture.ranges();
    return YourNormalFixture._(data: fixture.data, trendFails: true);
  }

  final YourNormal? data;
  final bool failing;
  final bool pending;
  final DateTime? offlineAt;
  final bool trendFails;

  /// The signal whose row the page opens as the widget mounts.
  final String? expandId;

  final MockYourNormalService normal = MockYourNormalService();
  final MockTrendsService trends = MockTrendsService();
  final ConnectivityState connectivity = ConnectivityState();

  YourNormalController put() {
    if (pending) {
      when(
        () => normal.fetchDay(healthDayKey),
      ).thenAnswer((_) => Completer<YourNormal>().future);
    } else if (failing) {
      when(() => normal.fetchDay(any())).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/your-normal',
        ),
      );
    } else {
      when(() => normal.fetchDay(any())).thenAnswer((_) async => data!);
    }
    when(
      () => trends.hrvTrend(
        dayKey: any(named: 'dayKey'),
        period: TrendPeriod.month,
      ),
    ).thenAnswer((_) async => _trend());
    when(
      () => trends.rhrTrend(
        dayKey: any(named: 'dayKey'),
        period: TrendPeriod.month,
      ),
    ).thenAnswer((_) async => _trend());
    when(
      () => trends.breathTrend(
        dayKey: any(named: 'dayKey'),
        period: TrendPeriod.month,
      ),
    ).thenAnswer((_) async => _trend());
    when(
      () => trends.tempTrend(
        dayKey: any(named: 'dayKey'),
        period: TrendPeriod.month,
      ),
    ).thenAnswer((_) async => _trend());
    final saved = offlineAt;
    if (saved != null) connectivity.markSavedCopy(saved);
    final controller = YourNormalController(
      dayKey: healthDayKey,
      normal: normal,
      trends: trends,
      connectivity: connectivity,
    );
    Get.put(controller);
    final open = expandId;
    if (open != null) {
      unawaited(controller.load().then((_) => controller.expand(open)));
    }
    return controller;
  }

  Future<MetricTrendSummary> _trend() async {
    if (trendFails) {
      throw const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/daily-metrics',
      );
    }
    return monthTrend();
  }
}

/// The six habits OpenPencil draws, summing to −2.9 years.
const List<HabitAgeHabit> _habitAgeHabits = [
  HabitAgeHabit(key: 'strength', label: 'Strength', effectYears: 0),
  HabitAgeHabit(
    key: 'vo2max',
    label: 'VO2 max',
    effectYears: -1.0,
    input: '46 ml/kg/min',
  ),
  HabitAgeHabit(
    key: 'steps',
    label: 'Steps',
    effectYears: -0.8,
    input: '11,240 a day',
  ),
  HabitAgeHabit(
    key: 'regularity',
    label: 'Regularity',
    effectYears: -0.4,
    input: 'Bedtimes steady',
  ),
  HabitAgeHabit(
    key: 'rhr',
    label: 'Resting HR',
    effectYears: -0.7,
    input: '54 bpm asleep',
  ),
  HabitAgeHabit(
    key: 'sleep',
    label: 'Time asleep',
    effectYears: 0,
    input: '7h 46m a night',
  ),
];

/// The birth date that makes the frame's owner 34 on [healthDayKey].
final UserProfileDetails _habitAgeProfile = UserProfileDetails(
  birthDate: DateTime.utc(1992, 6, 15),
  sex: 'male',
);

/// The seven nights OpenPencil's breathing chart draws, ending on [healthDayKey].
List<BreathingNight> _breathingNights({double latest = 4.2}) => [
  const BreathingNight(dayKey: '2026-11-24', perHour: 3.9),
  const BreathingNight(dayKey: '2026-11-25', perHour: 4.6),
  const BreathingNight(dayKey: '2026-11-26', perHour: 3.2),
  const BreathingNight(dayKey: '2026-11-27', perHour: 5.1),
  const BreathingNight(dayKey: '2026-11-28', perHour: 4.0),
  const BreathingNight(dayKey: '2026-11-29', perHour: 4.8),
  BreathingNight(dayKey: healthDayKey, perHour: latest),
];

/// A breathing screen: last night, the band and the notes.
class BreathingFixture {
  BreathingFixture._({
    this.day,
    this.note,
    this.failing = false,
    this.pending = false,
    this.offlineAt,
    this.notesFail = false,
  });

  /// 4.2 inside the 2.5 to 5.5 band, with 33 events.
  factory BreathingFixture.inBand({String? note = 'a quiet night'}) =>
      BreathingFixture._(
        day: BreathingDay(
          dayKey: healthDayKey,
          events: 33,
          perHour: 4.2,
          band: const BreathingBand(low: 2.5, high: 5.5),
          nights7: _breathingNights(),
        ),
        note: note,
      );

  /// 0.0 with no band yet: the server needs seven nights before it serves one.
  factory BreathingFixture.noBand() => BreathingFixture._(
    day: BreathingDay(
      dayKey: healthDayKey,
      events: 0,
      perHour: 0,
      band: null,
      nights7: _breathingNights(),
    ),
    note: null,
  );

  /// 7.8 above the band with 47 events; one of the seven nights is above.
  factory BreathingFixture.aboveBand({String? note = 'just one night'}) =>
      BreathingFixture._(
        day: BreathingDay(
          dayKey: healthDayKey,
          events: 47,
          perHour: 7.8,
          band: const BreathingBand(low: 2.5, high: 5.5),
          nights7: _breathingNights(latest: 7.8),
        ),
        note: note,
      );

  /// No value for last night; the band and three earlier nights still show.
  factory BreathingFixture.noData({String? note = 'wear it tonight'}) =>
      BreathingFixture._(
        day: const BreathingDay(
          dayKey: healthDayKey,
          band: BreathingBand(low: 2.5, high: 5.5),
          nights7: [
            BreathingNight(dayKey: '2026-11-24', perHour: 3.9),
            BreathingNight(dayKey: '2026-11-26', perHour: 4.6),
            BreathingNight(dayKey: '2026-11-28', perHour: 3.3),
          ],
        ),
        note: note,
      );

  factory BreathingFixture.failed() => BreathingFixture._(failing: true);

  /// A failed read with the phone offline: the notice names the connection.
  factory BreathingFixture.failedOffline() =>
      BreathingFixture._(failing: true, offlineAt: healthIst(21, 2));

  factory BreathingFixture.loading() => BreathingFixture._(pending: true);

  /// The saved copy from 21:02, with the frame's 4.2.
  factory BreathingFixture.offline() {
    final fixture = BreathingFixture.inBand(note: null);
    return BreathingFixture._(day: fixture.day, offlineAt: healthIst(21, 2));
  }

  /// A failed note read on an otherwise loaded day.
  factory BreathingFixture.notesFail() {
    final fixture = BreathingFixture.inBand(note: null);
    return BreathingFixture._(day: fixture.day, notesFail: true);
  }

  final BreathingDay? day;
  final String? note;
  final bool failing;
  final bool pending;
  final DateTime? offlineAt;
  final bool notesFail;

  final MockHealthMetricsService health = MockHealthMetricsService();
  final MockNotesService notes = MockNotesService();
  final ConnectivityState connectivity = ConnectivityState();

  BreathingController put() {
    when(() => notes.fetchDay(any())).thenAnswer((_) async {
      if (notesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/notes',
        );
      }
      return healthNotes(note, slot: BreathingController.noteSlot);
    });
    if (pending) {
      when(
        () => health.fetchBreathing(healthDayKey),
      ).thenAnswer((_) => Completer<BreathingDay>().future);
    } else if (failing) {
      when(() => health.fetchBreathing(any())).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: HealthMetricsService.breathingPath,
        ),
      );
    } else {
      when(() => health.fetchBreathing(any())).thenAnswer((_) async => day!);
    }
    final saved = offlineAt;
    if (saved != null && !failing) connectivity.markSavedCopy(saved);
    if (saved != null && failing) connectivity.offline.value = true;
    final controller = BreathingController(
      dayKey: healthDayKey,
      healthMetrics: health,
      notes: notes,
      connectivity: connectivity,
    );
    Get.put(controller);
    return controller;
  }
}

/// Builds the Habit Age data for one OpenPencil state over mock services.
class HabitAgeFixture {
  HabitAgeFixture._({
    this.week,
    this.note,
    this.profileDetails,
    this.failing = false,
    this.pending = false,
    this.offlineAt,
    this.notesFail = false,
    this.profileFails = false,
  });

  /// 31 years, likely 30 to 33, aging at 0.8 years a year.
  factory HabitAgeFixture.estimate({
    String? note = 'an estimate, not a verdict',
  }) => HabitAgeFixture._(
    week: const HabitAgeWeek(
      weekStart: healthDayKey,
      age: 31,
      low: 30,
      high: 33,
      pace: 0.8,
      habits: _habitAgeHabits,
      nextUpdate: '2026-12-06',
      wornDays: HabitAgeCoverage(n: 30, of: 30),
      fullDays: HabitAgeCoverage(n: 20, of: 20),
      sleepNights: HabitAgeCoverage(n: 7, of: 7),
    ),
    note: note,
    profileDetails: _habitAgeProfile,
  );

  /// 18 of 30 worn days: the first estimate is still building.
  factory HabitAgeFixture.building({String? note = 'learning you'}) =>
      HabitAgeFixture._(
        week: const HabitAgeWeek(
          weekStart: healthDayKey,
          withheld: 'building',
          nextUpdate: '2026-12-06',
          wornDays: HabitAgeCoverage(n: 18, of: 30),
        ),
        note: note,
        profileDetails: _habitAgeProfile,
      );

  /// 12 of 20 full days and 5 of 7 sleep nights.
  factory HabitAgeFixture.notEnoughData({
    String? note = 'give it a few days',
  }) => HabitAgeFixture._(
    week: const HabitAgeWeek(
      weekStart: '2026-11-23',
      withheld: 'not_enough_data',
      habits: [
        HabitAgeHabit(key: 'rhr', label: 'Resting HR', reason: 'More nights'),
      ],
      fullDays: HabitAgeCoverage(n: 12, of: 20),
      sleepNights: HabitAgeCoverage(n: 5, of: 7),
    ),
    note: note,
    profileDetails: _habitAgeProfile,
  );

  /// Birth date and sex both missing.
  factory HabitAgeFixture.needsProfile({String? note = 'two quick adds'}) =>
      HabitAgeFixture._(
        week: const HabitAgeWeek(
          weekStart: healthDayKey,
          withheld: 'needs_profile',
        ),
        note: note,
        profileDetails: const UserProfileDetails(),
      );

  /// Sex missing, birth date present, and no hand note: one Add row.
  factory HabitAgeFixture.oneFieldGap() => HabitAgeFixture._(
    week: const HabitAgeWeek(
      weekStart: healthDayKey,
      withheld: 'needs_profile',
    ),
    profileDetails: UserProfileDetails(birthDate: DateTime.utc(1992, 6, 15)),
  );

  factory HabitAgeFixture.failed() => HabitAgeFixture._(failing: true);

  factory HabitAgeFixture.loading() => HabitAgeFixture._(pending: true);

  /// The saved copy from 09:40, with the frame's 31.
  factory HabitAgeFixture.offline() {
    final fixture = HabitAgeFixture.estimate(note: null);
    return HabitAgeFixture._(
      week: fixture.week,
      profileDetails: fixture.profileDetails,
      offlineAt: healthIst(9, 2),
    );
  }

  /// A failed note read on an otherwise loaded week.
  factory HabitAgeFixture.notesFail() {
    final fixture = HabitAgeFixture.estimate(note: null);
    return HabitAgeFixture._(
      week: fixture.week,
      profileDetails: fixture.profileDetails,
      notesFail: true,
    );
  }

  /// A failed profile read on an otherwise loaded week.
  factory HabitAgeFixture.profileFail() {
    final fixture = HabitAgeFixture.estimate(note: null);
    return HabitAgeFixture._(week: fixture.week, profileFails: true);
  }

  final HabitAgeWeek? week;
  final String dayKey = healthDayKey;
  final String? note;
  final UserProfileDetails? profileDetails;
  final bool failing;
  final bool pending;
  final DateTime? offlineAt;
  final bool notesFail;
  final bool profileFails;

  final MockHealthMetricsService health = MockHealthMetricsService();
  final MockProfileService profileService = MockProfileService();
  final MockNotesService notes = MockNotesService();
  final ConnectivityState connectivity = ConnectivityState();

  HabitAgeController put() {
    when(() => notes.fetchDay(any())).thenAnswer((_) async {
      if (notesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/notes',
        );
      }
      return healthNotes(note, slot: HabitAgeController.noteSlot);
    });
    when(() => profileService.fetchProfile()).thenAnswer((_) async {
      if (profileFails) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: ProfileService.profilePath,
        );
      }
      return profileDetails ?? _habitAgeProfile;
    });
    if (pending) {
      when(
        () => health.fetchHabitAge(any()),
      ).thenAnswer((_) => Completer<HabitAgeWeek>().future);
    } else if (failing) {
      when(() => health.fetchHabitAge(any())).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: HealthMetricsService.habitAgePath,
        ),
      );
    } else {
      when(() => health.fetchHabitAge(any())).thenAnswer((_) async => week!);
    }
    final saved = offlineAt;
    if (saved != null) connectivity.markSavedCopy(saved);
    final controller = HabitAgeController(
      dayKey: dayKey,
      healthMetrics: health,
      profile: profileService,
      notes: notes,
      connectivity: connectivity,
    );
    Get.put(controller);
    return controller;
  }
}

/// The nine contributors of OpenPencil frame 00, with the detail fields the server
/// sends. [someMissing] removes the three readings frame 01 loses;
/// [hrvWithoutEffect] leaves one served effect absent.
List<ReadinessContributor> openPencilContributors({
  bool someMissing = false,
  bool hrvWithoutEffect = false,
}) => [
  ReadinessContributor(
    name: 'hrv',
    value: 52,
    delta: 4,
    x: 3.9512,
    center: 52,
    sd: 6,
    n: 14,
    z: 0.4,
    series7: const [50, 53, 49, 52, 51, 54, 52],
    effect: hrvWithoutEffect ? null : ContributorEffect.helping,
  ),
  const ReadinessContributor(
    name: 'sleeping_hr',
    value: 54,
    delta: -1,
    center: 54,
    sd: 4,
    n: 30,
    z: 0.1,
    series7: [55, 54, 53, 56, 54, 55, 54],
    effect: ContributorEffect.helping,
  ),
  const ReadinessContributor(
    name: 'sleep',
    value: 466,
    delta: 3,
    center: 466,
    sd: 40,
    n: 30,
    z: 0.3,
    series7: [451, 460, 455, 470, 465, 460, 466],
    effect: ContributorEffect.helping,
  ),
  const ReadinessContributor(
    name: 'hrv_balance',
    value: 432,
    delta: null,
    center: 432,
    sd: 35,
    n: 7,
    nights: 7,
    z: -0.2,
    series7: [420, 430, 425, 440, 432, 428, 432],
    effect: ContributorEffect.normal,
  ),
  ReadinessContributor(
    name: 'skin_temp',
    value: someMissing ? null : 34.33,
    delta: null,
    center: 34.2,
    sd: 0.3,
    n: 30,
    z: 0.2,
    series7: const [34.2, 34.4, 34.1, 34.3, 34.5, 34.2, 34.33],
    effect: ContributorEffect.normal,
  ),
  const ReadinessContributor(
    name: 'resp_rate',
    value: 14.2,
    delta: 0.0,
    center: 14.2,
    sd: 1.0,
    n: 30,
    z: 0.0,
    series7: [14.5, 14.1, 14.3, 13.9, 14.4, 14.0, 14.2],
    effect: ContributorEffect.normal,
  ),
  ReadinessContributor(
    name: 'load',
    value: someMissing ? null : 17.2,
    delta: -0.2,
    center: 18.6,
    sd: 5.0,
    n: someMissing ? 3 : 30,
    z: -1.2,
    series7: const [16.0, 17.0, 18.0, 17.5, 19.0, 18.0, 17.2],
    effect: ContributorEffect.holdingBackALittle,
  ),
  ReadinessContributor(
    name: 'blood_oxygen',
    value: someMissing ? null : 97,
    delta: null,
    center: 97,
    sd: 1.5,
    n: 14,
    z: 0.3,
    series7: const [96, 97, 98, 97, 96, 97, 97],
    effect: ContributorEffect.normal,
  ),
  const ReadinessContributor(
    name: 'heart_settled',
    value: 1414,
    delta: null,
    center: 1414,
    sd: 30,
    n: 14,
    z: 0.0,
    series7: [1400, 1420, 1410, 1415, 1405, 1425, 1414],
    effect: ContributorEffect.helping,
  ),
];

/// The seven days ending on [healthDayKey]: 7h 46m last night against a
/// 7h 12m seven-day mean.
///
/// [skinDeviations] are the seven days' `skinTempDeviationC`, oldest first;
/// the contributor itself carries the absolute temperature.
List<DayMetric> recoveryDays({
  List<ReadinessContributor>? contributors,
  int? readiness = 78,
  List<double?> skinDeviations = const [0.0, 0.2, -0.1, 0.1, 0.3, 0.0, 0.1],
}) {
  const sleeps = [420, 430, 425, 430, 428, 425, 466];
  final start = dayKeyToDate(healthDayKey).subtract(const Duration(days: 6));
  return [
    for (var index = 0; index < sleeps.length; index++)
      DayMetric(
        dayKey: dayKeyFor(start.add(Duration(days: index))),
        sleepMins: sleeps[index],
        sleepScore: index == sleeps.length - 1 ? 86 : null,
        skinTempDeviationC: skinDeviations[index],
        readiness: index == sleeps.length - 1 ? readiness : null,
        verdict: index == sleeps.length - 1 ? Verdict.push : null,
        readinessComponents: index == sleeps.length - 1
            ? ReadinessComponents(
                status: ReadinessStatus.scored,
                baselineNights: 30,
                flags: const [],
                contributors: contributors ?? openPencilContributors(),
              )
            : null,
      ),
  ];
}

/// The usual bands OpenPencil's detail card reads: HRV 44 to 68, resting HR 49 to
/// 58, breath 13.4 to 15.2 and skin temperature -0.3 to 0.4.
YourNormal healthYourNormal() => const YourNormal(
  dayKey: healthDayKey,
  baseline: YourNormalBaseline(nights: 9, of: 14),
  signals: [
    YourNormalSignal(id: 'hrv', today: 52, low: 44, high: 68),
    YourNormalSignal(id: 'rhr', today: 54, low: 49, high: 58),
    YourNormalSignal(id: 'breath', today: 14.2, low: 13.4, high: 15.2),
    YourNormalSignal(id: 'temp', today: 0.1, low: -0.3, high: 0.4),
  ],
);

/// Builds the Recovery contributors data for one OpenPencil state over mock services.
class RecoveryContributorsFixture {
  RecoveryContributorsFixture._({
    this.days = const [],
    this.note,
    this.failing = false,
    this.pending = false,
    this.offlineAt,
    this.notesFail = false,
    this.normalFails = false,
  });

  /// Nine of nine, 78 Push, 52 ms HRV helping.
  factory RecoveryContributorsFixture.nine({
    String? note = "yesterday's Load weighed in",
  }) => RecoveryContributorsFixture._(days: recoveryDays(), note: note);

  /// Six of nine: skin temp and blood oxygen have no reading, Load is still
  /// learning its baseline.
  factory RecoveryContributorsFixture.someMissing({
    String? note = "scored from what's there",
  }) => RecoveryContributorsFixture._(
    days: recoveryDays(
      contributors: openPencilContributors(someMissing: true),
      skinDeviations: const [0.0, 0.2, -0.1, 0.1, 0.3, 0.0, null],
    ),
    note: note,
  );

  /// Nine readings whose skin temperature deviations are [deviations], oldest
  /// first, ending on the selected day.
  factory RecoveryContributorsFixture.skinTemp(List<double?> deviations) =>
      RecoveryContributorsFixture._(
        days: recoveryDays(skinDeviations: deviations),
      );

  /// Nine readings, with the HRV state word left off the wire.
  factory RecoveryContributorsFixture.withoutEffect() =>
      RecoveryContributorsFixture._(
        days: recoveryDays(
          contributors: openPencilContributors(hrvWithoutEffect: true),
        ),
      );

  factory RecoveryContributorsFixture.failed() =>
      RecoveryContributorsFixture._(failing: true);

  factory RecoveryContributorsFixture.loading() =>
      RecoveryContributorsFixture._(pending: true);

  /// The saved copy from 09:02, with the frame's 78.
  factory RecoveryContributorsFixture.offline() {
    final fixture = RecoveryContributorsFixture.nine(note: null);
    return RecoveryContributorsFixture._(
      days: fixture.days,
      offlineAt: healthIst(9, 2),
    );
  }

  /// A failed note read on an otherwise loaded day.
  factory RecoveryContributorsFixture.notesFail() {
    final fixture = RecoveryContributorsFixture.nine(note: null);
    return RecoveryContributorsFixture._(days: fixture.days, notesFail: true);
  }

  /// A failed usual-band read on an otherwise loaded day.
  factory RecoveryContributorsFixture.normalFail() {
    final fixture = RecoveryContributorsFixture.nine();
    return RecoveryContributorsFixture._(days: fixture.days, normalFails: true);
  }

  final List<DayMetric> days;
  final String? note;
  final bool failing;
  final bool pending;
  final DateTime? offlineAt;
  final bool notesFail;
  final bool normalFails;

  final MockDailyMetricsService metrics = MockDailyMetricsService();
  final MockYourNormalService normal = MockYourNormalService();
  final MockNotesService notes = MockNotesService();
  final ConnectivityState connectivity = ConnectivityState();

  RecoveryContributorsController put() {
    when(() => notes.fetchDay(any())).thenAnswer((_) async {
      if (notesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/notes',
        );
      }
      return healthNotes(note, slot: RecoveryContributorsController.noteSlot);
    });
    if (pending) {
      when(
        () => metrics.fetchRange(
          from: any(named: 'from'),
          to: any(named: 'to'),
        ),
      ).thenAnswer((_) => Completer<List<DayMetric>>().future);
    } else if (failing) {
      when(
        () => metrics.fetchRange(
          from: any(named: 'from'),
          to: any(named: 'to'),
        ),
      ).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/daily-metrics',
        ),
      );
    } else {
      when(
        () => metrics.fetchRange(
          from: any(named: 'from'),
          to: any(named: 'to'),
        ),
      ).thenAnswer((_) async => days);
    }
    when(() => normal.fetchDay(any())).thenAnswer((_) async {
      if (normalFails) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/your-normal',
        );
      }
      return healthYourNormal();
    });
    final saved = offlineAt;
    if (saved != null) connectivity.markSavedCopy(saved);
    final controller = RecoveryContributorsController(
      dayKey: healthDayKey,
      metrics: metrics,
      normal: normal,
      notes: notes,
      connectivity: connectivity,
    );
    Get.put(controller);
    return controller;
  }
}

/// Builds the Night vitals data for one OpenPencil state over mock services.
class NightVitalsFixture {
  NightVitalsFixture._({
    this.night,
    this.note,
    this.failing = false,
    this.pending = false,
    this.offlineAt,
    this.notesFail = false,
  });

  /// 47 at 03:40, 54 asleep, 52 HRV, 22:58 to 06:44.
  factory NightVitalsFixture.lines({String? note = 'settled early'}) =>
      NightVitalsFixture._(
        night: NightVitals(
          dayKey: healthDayKey,
          sleepStart: healthIstOn('2026-11-29', 22, 58),
          sleepEnd: healthIstOn(healthDayKey, 6, 44),
          hrMin: 47,
          hrMinAt: healthIstOn(healthDayKey, 3, 40),
          hrAvgAsleep: 54,
          hrv: 52,
          hrSeries: [
            NightVitalsPoint(ts: healthIstOn('2026-11-29', 23, 5), value: 58),
            NightVitalsPoint(ts: healthIstOn(healthDayKey, 3, 40), value: 47),
            NightVitalsPoint(ts: healthIstOn(healthDayKey, 6, 40), value: 55),
          ],
          breathSeries: [
            NightVitalsPoint(ts: healthIstOn('2026-11-29', 23, 5), value: 14.2),
            NightVitalsPoint(ts: healthIstOn(healthDayKey, 3, 40), value: 14.1),
            NightVitalsPoint(ts: healthIstOn(healthDayKey, 6, 30), value: 14.3),
          ],
        ),
        note: note,
      );

  /// The night with no heart rate line.
  factory NightVitalsFixture.noNightHr({String? note = 'strap was off'}) =>
      NightVitalsFixture._(
        night: NightVitals(
          dayKey: healthDayKey,
          sleepStart: healthIstOn('2026-11-29', 22, 58),
          sleepEnd: healthIstOn(healthDayKey, 6, 44),
        ),
        note: note,
      );

  factory NightVitalsFixture.failed() => NightVitalsFixture._(failing: true);

  factory NightVitalsFixture.loading() => NightVitalsFixture._(pending: true);

  /// The saved copy from 09:02, with the frame's 47.
  factory NightVitalsFixture.offline() {
    final fixture = NightVitalsFixture.lines(note: null);
    return NightVitalsFixture._(
      night: fixture.night,
      offlineAt: healthIst(9, 2),
    );
  }

  /// A failed note read on an otherwise loaded night.
  factory NightVitalsFixture.notesFail() {
    final fixture = NightVitalsFixture.lines(note: null);
    return NightVitalsFixture._(night: fixture.night, notesFail: true);
  }

  final NightVitals? night;
  final String? note;
  final bool failing;
  final bool pending;
  final DateTime? offlineAt;
  final bool notesFail;

  final MockSleepService sleep = MockSleepService();
  final MockNotesService notes = MockNotesService();
  final ConnectivityState connectivity = ConnectivityState();

  NightVitalsController put() {
    when(() => notes.fetchDay(any())).thenAnswer((_) async {
      if (notesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/notes',
        );
      }
      return healthNotes(note, slot: NightVitalsController.noteSlot);
    });
    if (pending) {
      when(
        () => sleep.fetchNightVitals(any()),
      ).thenAnswer((_) => Completer<NightVitals>().future);
    } else if (failing) {
      when(() => sleep.fetchNightVitals(any())).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/nights',
        ),
      );
    } else {
      when(() => sleep.fetchNightVitals(any())).thenAnswer((_) async => night!);
    }
    final saved = offlineAt;
    if (saved != null) connectivity.markSavedCopy(saved);
    final controller = NightVitalsController(
      dayKey: healthDayKey,
      sleep: sleep,
      notes: notes,
      connectivity: connectivity,
    );
    Get.put(controller);
    return controller;
  }
}

/// The VO2 max page in the state one test needs.
class Vo2MaxFixture {
  Vo2MaxFixture._({
    this.day,
    this.note,
    this.failing = false,
    this.pending = false,
    this.offlineAt,
    this.notesFail = false,
    this.profileFail = false,
    this.profileDetails,
    this.withSheet = false,
  });

  /// 46.4 good for 34, with the scale, the four runs and the strip.
  factory Vo2MaxFixture.value({String? note = 'good for your age'}) =>
      Vo2MaxFixture._(day: healthVo2Max(), note: note);

  /// The value state with the source sheet open.
  factory Vo2MaxFixture.sourceSheet() =>
      Vo2MaxFixture._(day: healthVo2Max(), withSheet: true);

  /// No estimate, with the scale still drawn.
  factory Vo2MaxFixture.noEstimate({String? note = 'one run will do'}) =>
      Vo2MaxFixture._(
        day: healthVo2Max(
          value: null,
          reason: Vo2MaxController.noEstimateReason,
        ),
        note: note,
      );

  /// A carried value with no band and no scale.
  factory Vo2MaxFixture.needsProfile({String? note}) => Vo2MaxFixture._(
    day: Vo2MaxDay(
      dayKey: healthDayKey,
      value: 46.4,
      unit: 'ml/kg/min',
      reason: Vo2MaxController.needsProfileReason,
      sources: healthVo2Sources(),
      totals30: healthVo2Totals(),
    ),
    note: note,
    profileDetails: healthProfile(withBirthDate: false),
  );

  /// A full value with ten runs behind it, more than the sheet fits whole.
  factory Vo2MaxFixture.manySources() => Vo2MaxFixture._(
    day: healthVo2Max(
      sources: [
        for (var index = 0; index < 10; index++)
          Vo2MaxSource(
            dayKey: shiftDayKey(healthDayKey, -index * 3),
            value: 46.4 - index * 0.2,
            sportName: index.isEven ? 'Run' : 'Brisk walk',
          ),
      ],
    ),
  );

  /// A full value with a profile that has no birth date.
  factory Vo2MaxFixture.profileMissing() => Vo2MaxFixture._(
    day: healthVo2Max(),
    profileDetails: healthProfile(withBirthDate: false),
  );

  factory Vo2MaxFixture.failed() => Vo2MaxFixture._(failing: true);

  factory Vo2MaxFixture.loading() => Vo2MaxFixture._(pending: true);

  /// The saved copy from 09:40, with the frame's 46.4.
  factory Vo2MaxFixture.offline() =>
      Vo2MaxFixture._(day: healthVo2Max(), offlineAt: healthIst(9, 40));

  /// A failed note read on an otherwise loaded day.
  factory Vo2MaxFixture.notesFail() =>
      Vo2MaxFixture._(day: healthVo2Max(), notesFail: true);

  /// A failed profile read on an otherwise loaded day.
  factory Vo2MaxFixture.profileFail() =>
      Vo2MaxFixture._(day: healthVo2Max(), profileFail: true);

  final Vo2MaxDay? day;
  final String? note;
  final bool failing;
  final bool pending;
  final DateTime? offlineAt;
  final bool notesFail;
  final bool profileFail;
  final UserProfileDetails? profileDetails;
  final bool withSheet;
  final String dayKey = healthDayKey;

  final MockHealthMetricsService health = MockHealthMetricsService();
  final MockNotesService notes = MockNotesService();
  final MockProfileService profileService = MockProfileService();
  final ConnectivityState connectivity = ConnectivityState();

  Vo2MaxController create() {
    when(() => notes.fetchDay(any())).thenAnswer((_) async {
      if (notesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/notes',
        );
      }
      return healthNotes(note, slot: Vo2MaxController.noteSlot);
    });
    when(() => profileService.fetchProfile()).thenAnswer((_) async {
      if (profileFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: ProfileService.profilePath,
        );
      }
      return profileDetails ?? healthProfile();
    });
    if (pending) {
      when(
        () => health.fetchVo2Max(dayKey),
      ).thenAnswer((_) => Completer<Vo2MaxDay>().future);
    } else if (failing) {
      when(() => health.fetchVo2Max(any())).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: HealthMetricsService.vo2MaxPath,
        ),
      );
    } else {
      when(() => health.fetchVo2Max(any())).thenAnswer((_) async => day!);
    }
    final saved = offlineAt;
    if (saved != null) connectivity.markSavedCopy(saved);
    final controller = Vo2MaxController(
      dayKey: dayKey,
      healthMetrics: health,
      notes: notes,
      profile: profileService,
      connectivity: connectivity,
    );
    if (withSheet) controller.sourceSheetOpen.value = true;
    return controller;
  }

  /// Puts the controller where the view finds it.
  Vo2MaxController put() {
    final controller = create();
    Get.put(controller);
    return controller;
  }
}

/// The Distance page in the state one test needs.
class DistanceFixture {
  DistanceFixture._({
    this.day,
    this.stepsDay,
    this.activities = const [],
    this.note,
    this.dayKey = healthDayKey,
    this.failing = false,
    this.pending = false,
    this.offlineAt,
    this.notesFail = false,
    this.stepsFail = false,
    this.activitiesFail = false,
    this.profileFail = false,
  });

  /// 7.3 km with a route hour and no workout row.
  factory DistanceFixture.dayTotal({
    String? note = 'phone came along',
    String? dayKey,
  }) => DistanceFixture._(
    day: healthDistance(),
    stepsDay: healthStepsDay(),
    note: note,
    dayKey: dayKey ?? healthDayKey,
  );

  /// OpenPencil's own day: 8.4 km, route 5.9 and steps 2.5, the route in hour 7.
  factory DistanceFixture.openPencilDayTotal() => DistanceFixture._(
    day: healthOpenPencilDistance(),
    stepsDay: healthStepsDay(),
    note: 'phone came along',
  );

  /// OpenPencil's route day, with the 07:10 Outdoor Running workout.
  factory DistanceFixture.openPencilFromRoute() => DistanceFixture._(
    day: healthOpenPencilDistance(),
    stepsDay: healthStepsDay(),
    activities: [healthRouteActivity()],
  );

  /// OpenPencil's step-only day: about 7.9 km, all of it estimated.
  factory DistanceFixture.openPencilEstimated() => DistanceFixture._(
    day: healthOpenPencilDistance(withRoute: false),
    stepsDay: healthStepsDay(),
  );

  /// The route hour with its Outdoor Running workout.
  factory DistanceFixture.fromRoute() => DistanceFixture._(
    day: healthDistance(),
    stepsDay: healthStepsDay(),
    activities: [healthRouteActivity()],
  );

  /// A day with no route metres, all of it estimated from steps.
  factory DistanceFixture.estimated({String? note}) => DistanceFixture._(
    day: healthDistance(withRoute: false),
    stepsDay: healthStepsDay(),
    note: note,
  );

  factory DistanceFixture.failed() => DistanceFixture._(failing: true);

  factory DistanceFixture.loading() => DistanceFixture._(pending: true);

  /// The saved copy from 09:40, with the frame's total.
  factory DistanceFixture.offline() => DistanceFixture._(
    day: healthDistance(),
    stepsDay: healthStepsDay(),
    offlineAt: healthIst(9, 40),
  );

  factory DistanceFixture.notesFail() => DistanceFixture._(
    day: healthDistance(),
    stepsDay: healthStepsDay(),
    notesFail: true,
  );

  /// A failed steps read on an otherwise loaded day.
  factory DistanceFixture.stepsFail() =>
      DistanceFixture._(day: healthDistance(), stepsFail: true);

  /// A failed activities read on a day with a route hour.
  factory DistanceFixture.activitiesFail() => DistanceFixture._(
    day: healthDistance(),
    stepsDay: healthStepsDay(),
    activitiesFail: true,
  );

  /// A failed profile read on an otherwise loaded day.
  factory DistanceFixture.profileFail() => DistanceFixture._(
    day: healthDistance(),
    stepsDay: healthStepsDay(),
    profileFail: true,
  );

  final DistanceDay? day;
  final StepsDay? stepsDay;
  final List<ActivityMetric> activities;
  final String? note;
  final String dayKey;
  final bool failing;
  final bool pending;
  final DateTime? offlineAt;
  final bool notesFail;
  final bool stepsFail;
  final bool activitiesFail;
  final bool profileFail;

  final MockHealthMetricsService health = MockHealthMetricsService();
  final MockStepsService steps = MockStepsService();
  final MockActivitiesService activityService = MockActivitiesService();
  final MockNotesService notes = MockNotesService();
  final MockProfileService profile = MockProfileService();
  final ConnectivityState connectivity = ConnectivityState();

  DistanceController create() {
    when(() => notes.fetchDay(any())).thenAnswer((_) async {
      if (notesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/notes',
        );
      }
      return healthNotes(note, slot: DistanceController.noteSlot);
    });
    when(() => profile.fetchProfile()).thenAnswer((_) async {
      if (profileFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: ProfileService.profilePath,
        );
      }
      return healthProfile();
    });
    when(() => steps.fetchDay(any())).thenAnswer((_) async {
      if (stepsFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/steps',
        );
      }
      return stepsDay!;
    });
    when(() => activityService.fetchDay(any())).thenAnswer((_) async {
      if (activitiesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/activities',
        );
      }
      return activities;
    });
    if (pending) {
      when(
        () => health.fetchDistance(dayKey),
      ).thenAnswer((_) => Completer<DistanceDay>().future);
    } else if (failing) {
      when(() => health.fetchDistance(any())).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: HealthMetricsService.distancePath,
        ),
      );
    } else {
      when(() => health.fetchDistance(any())).thenAnswer((_) async => day!);
    }
    final saved = offlineAt;
    if (saved != null) connectivity.markSavedCopy(saved);
    return DistanceController(
      dayKey: dayKey,
      healthMetrics: health,
      steps: steps,
      activities: activityService,
      notes: notes,
      profile: profile,
      connectivity: connectivity,
    );
  }

  /// Puts the controller where the view finds it.
  DistanceController put() {
    final controller = create();
    Get.put(controller);
    return controller;
  }
}

/// The picker values OpenPencil lists: Sleep 78, Resting HR 54, Stress 32,
/// Steps 11,240, Energy 62, Regularity 84.
DayMetric comparePickerDay() => const DayMetric(
  dayKey: healthDayKey,
  sleepScore: 78,
  restingHr: 54,
  stressAvg: 32,
  steps: 11240,
);

const List<CompareDayState> _openPencilCompareStates = [
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.mixed,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.mixed,
  CompareDayState.apart,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.mixed,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.apart,
  CompareDayState.together,
  CompareDayState.mixed,
  CompareDayState.together,
  CompareDayState.together,
];

/// The month OpenPencil draws: 24 together days, 4 mixed and 2 apart, with a served
/// count of 23 and a strong link. A [sharedDays] of 0 builds the no-overlap
/// reply.
CompareSeries openPencilCompareSeries({int sharedDays = 30}) {
  if (sharedDays == 0) {
    return const CompareSeries(
      range: 'month',
      metrics: ['hrv', 'vo2max'],
      sharedDays: 0,
    );
  }
  return CompareSeries(
    range: 'month',
    metrics: const ['hrv', 'sleepScore'],
    sharedDays: sharedDays,
    movedTogetherDays: 23,
    link: CompareLink.strong,
    series: [
      for (var index = 0; index < 30; index++)
        CompareDay(
          dayKey: shiftDayKey(healthDayKey, index - 29),
          a: _compareValue(44, 12, index),
          b: _compareValue(62, 10, index, phase: 0.4),
          state: _openPencilCompareStates[index],
        ),
    ],
  );
}

/// A smooth day value: OpenPencil draws the two lines as slow waves that track each
/// other, so the chart reads as one pair rather than noise.
double _compareValue(int mid, int swing, int index, {double phase = 0}) =>
    (mid + swing * math.sin(index / 2.2 + phase)).toDouble();

/// The saved copy OpenPencil draws: 22 of 29 shared days, its own lighter pattern.
CompareSeries openPencilCompareOfflineSeries() => CompareSeries(
  range: 'month',
  metrics: const ['hrv', 'sleepScore'],
  sharedDays: 29,
  movedTogetherDays: 22,
  link: CompareLink.strong,
  series: [
    for (var index = 0; index < 30; index++)
      CompareDay(
        dayKey: shiftDayKey(healthDayKey, index - 29),
        a: _compareValue(44, 12, index),
        b: _compareValue(62, 10, index, phase: 0.4),
        state: _openPencilCompareOfflineStates[index],
      ),
  ],
);

/// HRV against Recovery time: 9 of 30 days moved together and the days
/// without a workout have only HRV, so the server sends them mixed.
CompareSeries openPencilCompareRecoverySeries() {
  const hours = <int?>[
    null,
    18,
    null,
    22,
    null,
    null,
    9,
    null,
    24,
    null,
    null,
    20,
    null,
    26,
    null,
    null,
    32,
    null,
    28,
    null,
    null,
    21,
    null,
    27,
    null,
    11,
    null,
    19,
    null,
    null,
  ];
  return CompareSeries(
    range: 'month',
    metrics: const ['hrv', 'recoveryTime'],
    sharedDays: 30,
    movedTogetherDays: 9,
    link: CompareLink.some,
    series: [
      for (var index = 0; index < 30; index++)
        CompareDay(
          dayKey: shiftDayKey(healthDayKey, index - 29),
          a: _compareValue(44, 12, index),
          b: hours[index]?.toDouble(),
          state: _openPencilCompareRecoveryStates[index],
        ),
    ],
  );
}

const List<CompareDayState> _openPencilCompareRecoveryStates = [
  CompareDayState.mixed,
  CompareDayState.together,
  CompareDayState.mixed,
  CompareDayState.together,
  CompareDayState.mixed,
  CompareDayState.mixed,
  CompareDayState.apart,
  CompareDayState.mixed,
  CompareDayState.together,
  CompareDayState.mixed,
  CompareDayState.mixed,
  CompareDayState.together,
  CompareDayState.mixed,
  CompareDayState.together,
  CompareDayState.mixed,
  CompareDayState.mixed,
  CompareDayState.apart,
  CompareDayState.mixed,
  CompareDayState.together,
  CompareDayState.mixed,
  CompareDayState.mixed,
  CompareDayState.together,
  CompareDayState.mixed,
  CompareDayState.together,
  CompareDayState.mixed,
  CompareDayState.apart,
  CompareDayState.mixed,
  CompareDayState.together,
  CompareDayState.mixed,
  CompareDayState.mixed,
];

const List<CompareDayState> _openPencilCompareOfflineStates = [
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.mixed,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.mixed,
  CompareDayState.apart,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.mixed,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.together,
  CompareDayState.apart,
  CompareDayState.mixed,
  CompareDayState.together,
  CompareDayState.together,
];

/// Noon on [healthDayKey] in IST, the clock the Compare tests run on.
DateTime healthCompareNow() => healthIst(12, 0);

/// Builds the Compare data for one OpenPencil state over mock services.
class CompareFixture {
  CompareFixture._({
    this.series,
    this.note,
    this.noteSlot,
    this.metricA = CompareController.defaultMetricA,
    this.metricB = CompareController.defaultMetricB,
    this.failing = false,
    this.pending = false,
    this.offlineAt,
    this.notesFail = false,
    this.dailyFails = false,
    this.now = healthCompareNow,
  });

  /// The chart with 23 of 30 days moved together.
  factory CompareFixture.overlaid({
    String? note = 'often move together',
    String metricA = CompareController.defaultMetricA,
    DateTime Function()? now,
  }) => CompareFixture._(
    series: openPencilCompareSeries(),
    metricA: metricA,
    note: note,
    noteSlot: CompareController.overlaidSlot,
    now: now ?? healthCompareNow,
  );

  /// HRV against VO2 max with no shared day.
  factory CompareFixture.noOverlap({String? note = 'VO2 needs a workout'}) =>
      CompareFixture._(
        series: openPencilCompareSeries(sharedDays: 0),
        metricB: 'vo2max',
        note: note,
        noteSlot: CompareController.noOverlapSlot,
      );

  /// HRV against Recovery time: a some link, 9 of 30 together and the
  /// no-workout days mixed.
  factory CompareFixture.recoveryTime({
    String metricB = CompareController.defaultMetricB,
  }) => CompareFixture._(
    series: openPencilCompareRecoverySeries(),
    metricB: metricB,
    note: 'sometimes together',
    noteSlot: CompareController.overlaidSlot,
  );

  factory CompareFixture.failed() => CompareFixture._(failing: true);

  factory CompareFixture.loading() => CompareFixture._(pending: true);

  /// The saved copy from 09:40.
  factory CompareFixture.offline() => CompareFixture._(
    series: openPencilCompareOfflineSeries(),
    offlineAt: healthIst(9, 40),
  );

  /// A failed note read on an otherwise loaded chart.
  factory CompareFixture.notesFail() =>
      CompareFixture._(series: openPencilCompareSeries(), notesFail: true);

  /// A failed day read, which hides the four day-metric picker rows.
  factory CompareFixture.pickerDayFails() =>
      CompareFixture._(series: openPencilCompareSeries(), dailyFails: true);

  final CompareSeries? series;
  final String? note;
  final String? noteSlot;
  final String metricA;
  final String metricB;
  final bool failing;
  final bool pending;
  final DateTime? offlineAt;
  final bool notesFail;
  final bool dailyFails;
  final DateTime Function() now;

  final MockMetricSeriesService metricSeries = MockMetricSeriesService();
  final MockDailyMetricsService daily = MockDailyMetricsService();
  final MockEnergyService energy = MockEnergyService();
  final MockHealthMetricsService health = MockHealthMetricsService();
  final MockNotesService notes = MockNotesService();
  final ConnectivityState connectivity = ConnectivityState();

  CompareController put() {
    when(() => notes.fetchDay(any())).thenAnswer((_) async {
      if (notesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/notes',
        );
      }
      return healthNotes(
        note,
        slot: noteSlot ?? CompareController.overlaidSlot,
      );
    });
    final pair = when(
      () => metricSeries.fetchCompare(
        metricA: any(named: 'metricA'),
        metricB: any(named: 'metricB'),
        range: any(named: 'range'),
      ),
    );
    if (pending) {
      pair.thenAnswer((_) => Completer<CompareSeries>().future);
    } else if (failing) {
      pair.thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/compare',
        ),
      );
    } else {
      pair.thenAnswer((invocation) async {
        final base = series!;
        final first = invocation.namedArguments[#metricA] as String;
        final second = invocation.namedArguments[#metricB] as String;
        final period = invocation.namedArguments[#range] as CompareRange;
        return CompareSeries(
          range: period.wire,
          metrics: [first, second],
          sharedDays: base.sharedDays,
          movedTogetherDays: base.movedTogetherDays,
          link: base.link,
          series: base.series,
        );
      });
    }
    when(() => daily.fetchDay(any())).thenAnswer((_) async {
      if (dailyFails) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/day-metrics',
        );
      }
      return comparePickerDay();
    });
    when(
      () => energy.fetchDay(any()),
    ).thenAnswer((_) async => const EnergyDay(dayKey: healthDayKey, now: 62));
    when(() => health.fetchRegularity(any())).thenAnswer(
      (_) async => const RegularityDay(dayKey: healthDayKey, index: 84),
    );
    final saved = offlineAt;
    if (saved != null) connectivity.markSavedCopy(saved);
    final controller = CompareController(
      metricA: metricA,
      metricB: metricB,
      metricSeries: metricSeries,
      daily: daily,
      energy: energy,
      healthMetrics: health,
      notes: notes,
      connectivity: connectivity,
      now: now,
    );
    Get.put(controller);
    return controller;
  }
}

/// The moment OpenPencil's per-workout frame reads: 21:15 on the day.
DateTime recoveryNow() => healthIst(21, 15);

RecoveryWorkout recoveryRun() => RecoveryWorkout(
  id: 'act_run',
  kind: ActivityKind.workout,
  title: 'Outdoor Running',
  endedAt: healthIst(7, 52),
  recoveryHours: 22,
);

RecoveryWorkout recoveryYoga() => RecoveryWorkout(
  kind: ActivityKind.workout,
  title: 'Yoga',
  endedAt: healthIst(20, 15),
  recoveryHours: 4,
);

RecoveryWorkout recoveryWalk() => RecoveryWorkout(
  kind: ActivityKind.auto,
  title: 'Walking',
  endedAt: healthIst(18, 40),
  recoveryHours: 2,
);

/// The hours-left frame: 9 of a 22 hour window left, ready at 05:52 on 1 Dec.
RecoveryTimeSummary openPencilRecoveryHoursLeft() => RecoveryTimeSummary(
  dayKey: healthDayKey,
  recovery: RecoveryTime(
    dayKey: healthDayKey,
    hoursLeft: 9,
    readyAt: healthIstOn('2026-12-01', 5, 52),
    workoutId: 'act_run',
    windowHours: 22,
  ),
  workouts: [recoveryRun(), recoveryYoga(), recoveryWalk()],
);

/// The recovered frame: Tuesday 05:52 for the run from the day before.
RecoveryTimeSummary openPencilRecoveryDone() => RecoveryTimeSummary(
  dayKey: healthDayKey,
  recovery: RecoveryTime(
    dayKey: healthDayKey,
    readyAt: healthIstOn('2026-12-01', 5, 52),
    workoutId: 'act_run',
    windowHours: 22,
    recovered: true,
  ),
  sourceWorkout: recoveryRun(),
  workouts: [recoveryRun(), recoveryYoga(), recoveryWalk()],
);

/// The no-workout frame: the route serves no workout and no window.
const RecoveryTimeSummary openPencilRecoveryNoWorkout = RecoveryTimeSummary(
  dayKey: healthDayKey,
  recovery: RecoveryTime(dayKey: healthDayKey),
);

/// Builds the Time to recover data for one OpenPencil state over mock services.
class RecoveryFixture {
  RecoveryFixture._({
    this.summary,
    this.note,
    this.failing = false,
    this.pending = false,
    this.offlineAt,
    this.notesFail = false,
    this.now,
  });

  /// 9 hours left of a 22 hour window, with three workouts listed.
  factory RecoveryFixture.hoursLeft({String? note = 'walks are fine'}) =>
      RecoveryFixture._(
        summary: openPencilRecoveryHoursLeft(),
        note: note,
        now: recoveryNow(),
      );

  /// Ready since Tuesday 05:52.
  factory RecoveryFixture.recovered({String? note}) =>
      RecoveryFixture._(summary: openPencilRecoveryDone(), note: note);

  factory RecoveryFixture.noWorkout({String? note}) =>
      RecoveryFixture._(summary: openPencilRecoveryNoWorkout, note: note);

  factory RecoveryFixture.failed() => RecoveryFixture._(failing: true);

  factory RecoveryFixture.loading() => RecoveryFixture._(pending: true);

  /// A saved copy from 21:02.
  factory RecoveryFixture.offline() => RecoveryFixture._(
    summary: openPencilRecoveryHoursLeft(),
    offlineAt: healthIst(21, 2),
    now: recoveryNow(),
  );

  factory RecoveryFixture.notesFail() => RecoveryFixture._(
    summary: openPencilRecoveryHoursLeft(),
    notesFail: true,
    now: recoveryNow(),
  );

  final RecoveryTimeSummary? summary;
  final String? note;
  final bool failing;
  final bool pending;
  final DateTime? offlineAt;
  final bool notesFail;
  final DateTime? now;

  final MockRecoveryTimeSummaryService summaryService =
      MockRecoveryTimeSummaryService();
  final MockNotesService notes = MockNotesService();
  final ConnectivityState connectivity = ConnectivityState();

  TimeToRecoverController put({DateTime Function()? clock}) {
    when(() => notes.fetchDay(any())).thenAnswer((_) async {
      if (notesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/notes',
        );
      }
      return healthNotes(note, slot: TimeToRecoverController.hoursLeftSlot);
    });
    if (pending) {
      when(
        () => summaryService.fetchDay(any()),
      ).thenAnswer((_) => Completer<RecoveryTimeSummary>().future);
    } else if (failing) {
      when(() => summaryService.fetchDay(any())).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/recovery-time',
        ),
      );
    } else {
      when(
        () => summaryService.fetchDay(any()),
      ).thenAnswer((_) async => summary!);
    }
    final saved = offlineAt;
    if (saved != null) connectivity.markSavedCopy(saved);
    final at = now;
    final controller = TimeToRecoverController(
      dayKey: healthDayKey,
      summary: summaryService,
      notes: notes,
      connectivity: connectivity,
      now: clock ?? (at == null ? null : () => at),
    );
    Get.put(controller);
    return controller;
  }
}
