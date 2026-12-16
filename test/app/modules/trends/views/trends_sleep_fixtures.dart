import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';

import 'trends_recovery_fixtures.dart';
import '../../../../support/fixed_today.dart';

/// The OpenPencil's hand note line for the Sleep frames.
const sleepNotes = DayNotes(
  dayKey: recoveryDayKey,
  notes: {
    'trends.trends-sleep.day': 'woke 4 times',
    'trends.trends-sleep.w': 'one short night',
    'trends.trends-sleep.m': 'solid month',
    'trends.trends-sleep.6m': 'sleep is steady',
  },
);

/// Puts a Sleep controller loaded with the OpenPencil's sample data.
TrendsController sleepController({
  required TrendPeriod period,
  bool partial = false,
}) {
  final service = MockTrendsService();
  if (period == TrendPeriod.day) {
    when(
      () => service.sleepDay(any()),
    ).thenAnswer((_) async => sleepDayFixture(partial: partial));
  } else {
    when(
      () => service.sleepTrend(
        dayKey: any(named: 'dayKey'),
        period: period,
      ),
    ).thenAnswer((_) async => sleepTrendFixture(period));
  }
  final controller = TrendsController(
    service,
    notes: notesService(sleepNotes),
    dayKeys: fixedToday(recoveryDayKey),
  );
  controller.metric.value = TrendsMetric.sleep;
  controller.period.value = period;
  Get.put(controller);
  return controller;
}

SleepDaySummary sleepDayFixture({bool partial = false}) {
  final started = DateTime.utc(2026, 11, 29, 17, 28);
  if (partial) {
    return SleepDaySummary(
      dayKey: recoveryDayKey,
      score: 86,
      totalMins: 466,
      efficiencyPct: 95,
      inBedMins: 491,
      naps: 0,
      deepMins: 98,
      remMins: 112,
      lightMins: 231,
      startedAt: started,
      endedAt: DateTime.utc(2026, 11, 29, 21, 42),
      stagesTruncated: true,
      stages: [
        SleepStagePoint(
          start: started,
          end: DateTime.utc(2026, 11, 29, 21, 19),
          type: 4,
        ),
        SleepStagePoint(
          start: DateTime.utc(2026, 11, 29, 21, 19),
          end: DateTime.utc(2026, 11, 29, 23, 11),
          type: 8,
        ),
        SleepStagePoint(
          start: DateTime.utc(2026, 11, 29, 23, 11),
          end: DateTime.utc(2026, 11, 30, 0, 49),
          type: 5,
        ),
      ],
    );
  }
  return SleepDaySummary(
    dayKey: recoveryDayKey,
    score: 86,
    totalMins: 466,
    efficiencyPct: 95,
    inBedMins: 491,
    awakeMins: 25,
    wakeEvents: 4,
    naps: 0,
    deepMins: 98,
    remMins: 112,
    lightMins: 231,
    startedAt: started,
    endedAt: DateTime.utc(2026, 11, 30, 1, 14),
    stages: [
      SleepStagePoint(
        start: started,
        end: DateTime.utc(2026, 11, 29, 21, 19),
        type: 4,
      ),
      SleepStagePoint(
        start: DateTime.utc(2026, 11, 29, 21, 19),
        end: DateTime.utc(2026, 11, 29, 23, 11),
        type: 8,
      ),
      SleepStagePoint(
        start: DateTime.utc(2026, 11, 29, 23, 11),
        end: DateTime.utc(2026, 11, 30, 0, 49),
        type: 5,
      ),
      SleepStagePoint(
        start: DateTime.utc(2026, 11, 30, 0, 49),
        end: DateTime.utc(2026, 11, 30, 1, 14),
        type: 7,
      ),
    ],
    sleepStress: const StressZoneBreakdown(
      minutes: {
        StressZone.low: 600,
        StressZone.medium: 150,
        StressZone.high: 50,
      },
      percent: {StressZone.low: 75, StressZone.medium: 17, StressZone.high: 8},
      average: 12,
    ),
    vsPrior30AsleepMins: 4,
  );
}

SleepTrendSummary sleepTrendFixture(TrendPeriod period) => switch (period) {
  TrendPeriod.day => throw ArgumentError('Day uses sleepDayFixture'),
  TrendPeriod.week => SleepTrendSummary(
    fromDayKey: '2026-11-24',
    toDayKey: recoveryDayKey,
    today: 86,
    averageScore: 80,
    averageAsleepMins: 472,
    averageEfficiencyPct: 95,
    shortNights: 1,
    points: _dailyPoints('2026-11-24', const [81, 27, 44, 56, 64, 73, 76]),
  ),
  TrendPeriod.month => SleepTrendSummary(
    fromDayKey: '2026-11-01',
    toDayKey: recoveryDayKey,
    today: 86,
    averageScore: 82,
    averageAsleepMins: 468,
    averageEfficiencyPct: 94,
    shortNights: 4,
    points: _dailyPoints('2026-11-01', const [
      56,
      71,
      86,
      42,
      76,
      61,
      81,
      90,
      49,
      37,
      68,
      78,
      59,
      46,
      73,
      86,
      32,
      51,
      66,
      71,
      39,
      54,
      61,
      81,
      27,
      44,
      56,
      64,
      73,
      76,
    ]),
  ),
  TrendPeriod.sixMonths || TrendPeriod.year => SleepTrendSummary(
    fromDayKey: '2026-06-04',
    toDayKey: recoveryDayKey,
    today: 86,
    averageScore: 81,
    averageAsleepMins: 471,
    averageEfficiencyPct: 93,
    shortNights: 22,
    points: _bucketPoints('2026-06-04', const [
      55,
      64,
      69,
      61,
      75,
      81,
      72,
      84,
      78,
      87,
      81,
      78,
    ]),
  ),
};

List<TrendPoint> _dailyPoints(String from, List<double> values) => [
  for (var index = 0; index < values.length; index++)
    TrendPoint(
      fromDayKey: shiftDayKey(from, index),
      toDayKey: shiftDayKey(from, index),
      value: values[index],
    ),
];

List<TrendPoint> _bucketPoints(String from, List<double> values) => [
  for (var index = 0; index < values.length; index++)
    TrendPoint(
      fromDayKey: shiftDayKey(from, index * 15),
      toDayKey: shiftDayKey(from, index * 15 + 14),
      value: values[index],
    ),
];
