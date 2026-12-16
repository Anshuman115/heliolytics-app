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

/// The OpenPencil's hand note line for the Stress frames.
const stressNotes = DayNotes(
  dayKey: recoveryDayKey,
  notes: {
    'trends.trends-stress.day': 'calm day',
    'trends.trends-stress.w': 'calm week',
    'trends.trends-stress.m': 'mostly low',
    'trends.trends-stress.6m': 'calmer lately',
  },
);

/// Puts a Stress controller loaded with the OpenPencil's sample data.
TrendsController stressController({required TrendPeriod period}) {
  final service = MockTrendsService();
  if (period == TrendPeriod.day) {
    when(
      () => service.stressDay(any()),
    ).thenAnswer((_) async => stressDayFixture());
  } else {
    when(
      () => service.stressTrend(
        dayKey: any(named: 'dayKey'),
        period: period,
      ),
    ).thenAnswer((_) async => stressTrendFixture(period));
  }
  final controller = TrendsController(
    service,
    notes: notesService(stressNotes),
    dayKeys: fixedToday(recoveryDayKey),
  );
  controller.metric.value = TrendsMetric.stress;
  controller.period.value = period;
  Get.put(controller);
  return controller;
}

const _hours = [
  16.0,
  14.0,
  13.0,
  11.0,
  12.0,
  18.0,
  32.0,
  43.0,
  38.0,
  27.0,
  23.0,
  30.0,
  36.0,
  47.0,
  40.0,
  34.0,
  26.0,
  22.0,
  28.0,
  32.0,
  25.0,
  20.0,
  18.0,
  14.0,
];

StressDaySummary stressDayFixture() => StressDaySummary(
  dayKey: recoveryDayKey,
  average: 32,
  latestAt: DateTime.utc(2026, 11, 30, 9, 2),
  latestValue: 45,
  hours: [
    for (var hour = 0; hour < _hours.length; hour++)
      StressHourPoint(hour: hour, value: _hours[hour]),
  ],
  wholeDay: const StressZoneBreakdown(
    minutes: {
      StressZone.low: 940,
      StressZone.medium: 390,
      StressZone.high: 110,
    },
    percent: {StressZone.low: 65, StressZone.medium: 27, StressZone.high: 8},
    average: 32,
  ),
  duringSleep: const StressZoneBreakdown(
    minutes: {StressZone.low: 420, StressZone.medium: 150, StressZone.high: 30},
    percent: {StressZone.low: 70, StressZone.medium: 25, StressZone.high: 5},
    average: 12,
  ),
  sleep: SleepSession(
    startedAt: DateTime.utc(2026, 11, 29, 17, 28),
    endedAt: DateTime.utc(2026, 11, 30, 1, 14),
    score: 86,
    totalMins: 466,
    deepMins: 98,
    remMins: 112,
    lightMins: 231,
    wakeMins: 25,
    stagesTruncated: false,
    stages: const [],
  ),
);

StressTrendSummary stressTrendFixture(TrendPeriod period) => switch (period) {
  TrendPeriod.day => throw ArgumentError('Day uses stressDayFixture'),
  TrendPeriod.week => StressTrendSummary(
    fromDayKey: '2026-11-24',
    toDayKey: recoveryDayKey,
    today: 32,
    average: 33.6,
    lowDays: 6,
    mediumDays: 1,
    highDays: 0,
    points: _dailyPoints('2026-11-24', const [30, 55, 46, 41, 37, 35, 38]),
  ),
  TrendPeriod.month => StressTrendSummary(
    fromDayKey: '2026-11-01',
    toDayKey: recoveryDayKey,
    today: 32,
    average: 33.5,
    lowDays: 24,
    mediumDays: 6,
    highDays: 0,
    points: _dailyPoints('2026-11-01', const [
      31,
      37,
      46,
      33,
      29,
      42,
      50,
      34,
      26,
      40,
      44,
      36,
      32,
      41,
      30,
      24,
      48,
      43,
      35,
      39,
      33,
      45,
      31,
      28,
      51,
      42,
      37,
      34,
      32,
      35,
    ]),
  ),
  TrendPeriod.sixMonths || TrendPeriod.year => StressTrendSummary(
    fromDayKey: '2026-06-04',
    toDayKey: recoveryDayKey,
    today: 32,
    average: 35.2,
    lowDays: 150,
    mediumDays: 28,
    highDays: 2,
    points: _bucketPoints('2026-06-04', const [
      52,
      49,
      47,
      51,
      46,
      44,
      48,
      43,
      42,
      40,
      43,
      44,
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
