import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/energy.dart';
import 'package:heliolytics/app/data/models/regularity_day.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/steps.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/models/trend_metric_summaries.dart';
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
import 'package:heliolytics/app/modules/health_metrics/controllers/energy_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/regularity_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/steps_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/your_normal_controller.dart';

/// The day every fixture draws: Monday 30 November 2026 in Pen.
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
  return DateTime.utc(parts[0], parts[1], parts[2], hour, minute)
      .subtract(const Duration(hours: 5, minutes: 30));
}

class MockEnergyService extends Mock implements EnergyService {}

class MockStepsService extends Mock implements StepsService {}

class MockSleepService extends Mock implements SleepService {}

class MockNotesService extends Mock implements NotesService {}

class MockDailyMetricsService extends Mock implements DailyMetricsService {}

class MockHealthMetricsService extends Mock implements HealthMetricsService {}

class MockYourNormalService extends Mock implements YourNormalService {}

class MockTrendsService extends Mock implements TrendsService {}

DayNotes healthNotes(String? note, {String slot = EnergyController.noteSlot}) =>
    DayNotes(
      dayKey: healthDayKey,
      notes: note == null ? const {} : {slot: note},
    );

/// The night Pen draws: 23:30 the evening before to 06:45, clipped to 00:00.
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

/// The 30 morning weights Pen's dot grid draws, oldest first.
const List<EnergyWakingBand?> _penBands = [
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

const List<StepsDayBand?> _penStepBands = [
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
  for (var index = 0; index < _penBands.length; index++)
    EnergyWakingDay(
      dayKey: _dayKeyAt(index),
      value: index == _penBands.length - 1 ? todayValue : 60 + index % 30,
      classification: _penBands[index],
    ),
];

List<StepsDayTotal> _totals30(int todaySteps) => [
  for (var index = 0; index < _penStepBands.length; index++)
    StepsDayTotal(
      dayKey: _dayKeyAt(index),
      steps: index == _penStepBands.length - 1 ? todaySteps : 8000 + index,
      classification: _penStepBands[index],
    ),
];

/// The [index]th day of the 30 ending on [healthDayKey].
String _dayKeyAt(int index) {
  final start = DateTime.utc(2026, 11, 1);
  final day = start.add(Duration(days: index));
  return '${day.year}-${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';
}

/// The curve Pen draws: a rise through the night to the waking value, then a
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

/// Builds the Energy data for one Pen state over mock services.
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
  }) =>
      EnergyFixture._(
        day: EnergyDay(
          dayKey: healthDayKey,
          now: now,
          recharged: 54,
          drained: 26,
          series: _curve(waking: 88, now: now, start: 46),
          drainSplit: const EnergyDrainSplit(
            movement: 14,
            stress: 7,
            awake: 5,
          ),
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
          drainSplit: const EnergyDrainSplit(
            movement: 8,
            stress: 9,
            awake: 4,
          ),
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

/// Builds the Steps data for one Pen state over mock services.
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
  }) =>
      StepsFixture._(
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
  factory StepsFixture.goalMet({String? note = 'an easy win'}) => StepsFixture._(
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
  factory StepsFixture.behindUsual({
    String? note = "a short walk helps",
  }) =>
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
    when(() => metrics.fetchDay(any())).thenAnswer(
      (_) async => DayMetric(dayKey: dayKey, steps: steps),
    );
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
      when(() => stepsService.fetchDay(any())).thenAnswer(
        (_) async => day!,
      );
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

List<int> _hours(Map<int, int> values) => [
  for (var hour = 0; hour < 24; hour++) values[hour] ?? 0,
];


/// The seven nights Pen's chart draws, newest last, ending on [healthDayKey]:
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

/// One night of the 30-night strip per day, oldest first: Pen's own mix of
/// regular, fair and irregular scores, 70 and up being regular.
List<RegularityNightScore> _regularitySeries(int count) => _seriesFrom(
  healthDayKey,
  count >= 30 ? _penScores : List<int>.filled(count, 78),
);

/// A strip of [scores] (oldest first) ending on [dayKey].
List<RegularityNightScore> _seriesFrom(String dayKey, List<int> scores) => [
  for (var index = 0; index < scores.length; index++)
    RegularityNightScore(
      dayKey: shiftDayKey(dayKey, index - scores.length + 1),
      score: scores[index],
    ),
];

/// The 30 cells of Pen's index frame, oldest first: 78 regular, 52 fair and
/// 41 irregular.
const List<int> _penScores = [
  52, 78, 52, 78, 78, 52, 52, 52, 78, 78, //
  52, 41, 52, 78, 78, 78, 52, 52, 78, 52, //
  52, 78, 78, 78, 52, 52, 78, 78, 52, 78, //
];

/// The day the irregular frame ends on: a Thursday, as its labels read.
const String _irregularDayKey = '2026-12-10';

/// The nights Pen's irregular frame draws, newest first: the second half of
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

/// The 30 cells of Pen's irregular frame, oldest first.
const List<int> _irregularScores = [
  52, 78, 52, 78, 78, 52, 52, 52, 78, 78, //
  52, 41, 52, 78, 52, 52, 52, 41, 52, 41, //
  52, 41, 52, 41, 52, 52, 41, 41, 41, 78, //
];

/// Builds the Regularity data for one Pen state over mock services.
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
      notes: notes,
      connectivity: connectivity,
    );
    Get.put(controller);
    return controller;
  }
}

/// The four overnight signals Pen draws, all inside their bands.
List<YourNormalSignal> _penSignals() => const [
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

/// Builds the Your normal data for one Pen state over mock services.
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
      signals: _penSignals(),
    ),
  );

  /// 9 of 14 nights: the partial bands and the learning chip.
  factory YourNormalFixture.buildingBaseline() => YourNormalFixture._(
    data: YourNormal(
      dayKey: healthDayKey,
      baseline: const YourNormalBaseline(nights: 9, of: 14),
      signals: _penSignals(),
    ),
  );

  /// The saved copy from 09:40 with the settled bands open.
  factory YourNormalFixture.offline() => YourNormalFixture._(
    data: YourNormal(
      dayKey: healthDayKey,
      baseline: const YourNormalBaseline(nights: 14, of: 14),
      signals: _penSignals(),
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
