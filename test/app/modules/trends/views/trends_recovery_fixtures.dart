import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/models/verdict.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';

const recoveryDayKey = '2026-11-30';

/// The Pen's hand note line for the Recovery range frames.
const recoveryNotes = DayNotes(
  dayKey: recoveryDayKey,
  notes: {
    'trends.trends-recovery.w': '3 days off normal',
    'trends.trends-recovery.m': '15 good days',
    'trends.trends-recovery.6m': 'a steady climb',
  },
);

class MockTrendsService extends Mock implements TrendsService {}

class MockNotesService extends Mock implements NotesService {}

/// A notes service that sends [dayNotes] for any day, empty by default.
MockNotesService notesService([DayNotes? dayNotes]) {
  final service = MockNotesService();
  when(() => service.fetchDay(any())).thenAnswer(
    (_) async => dayNotes ?? const DayNotes(dayKey: recoveryDayKey),
  );
  return service;
}

/// Puts a controller loaded with the Pen's Recovery sample data.
TrendsController recoveryController(TrendPeriod period) {
  final service = MockTrendsService();
  if (period == TrendPeriod.day) {
    when(
      () => service.recoveryDay(any()),
    ).thenAnswer((_) async => recoveryDayFixture());
  } else {
    when(
      () => service.recoveryTrend(
        dayKey: any(named: 'dayKey'),
        period: period,
      ),
    ).thenAnswer((_) async => recoveryTrendFixture(period));
  }
  final controller = TrendsController(
    service,
    notes: notesService(recoveryNotes),
    today: () => recoveryDayKey,
  );
  controller.period.value = period;
  Get.put(controller);
  return controller;
}

RecoveryDaySummary recoveryDayFixture() => const RecoveryDaySummary(
  dayKey: recoveryDayKey,
  readiness: 78,
  verdict: Verdict.push,
  status: ReadinessStatus.scored,
  baselineNights: 12,
  baselineAverage: 68,
  nightsScored: 12,
  contributors: {
    'hrv': RecoveryContributor(value: 52, delta: 8),
    'sleeping_hr': RecoveryContributor(value: 54, delta: -3),
    'resp_rate': RecoveryContributor(value: 14.2, delta: 0.2),
    'sleep': RecoveryContributor(value: 86, delta: 4),
  },
);

RecoveryTrendSummary recoveryTrendFixture(TrendPeriod period) =>
    switch (period) {
      TrendPeriod.day => throw ArgumentError('Day uses recoveryDayFixture'),
      TrendPeriod.week => RecoveryTrendSummary(
        fromDayKey: '2026-11-24',
        toDayKey: recoveryDayKey,
        today: 78,
        average: 70,
        goodDays: 4,
        fairDays: 2,
        lowDays: 1,
        bands: const [
          ReadinessBand.good,
          ReadinessBand.fair,
          ReadinessBand.good,
          ReadinessBand.good,
          ReadinessBand.fair,
          ReadinessBand.fair,
          ReadinessBand.good,
        ],
        points: _dailyPoints('2026-11-24', const [60, 48, 64, 76, 42, 36, 76]),
      ),
      TrendPeriod.month => RecoveryTrendSummary(
        fromDayKey: '2026-11-01',
        toDayKey: recoveryDayKey,
        today: 78,
        average: 68,
        goodDays: 15,
        fairDays: 14,
        lowDays: 1,
        bands: const [
          ReadinessBand.fair,
          ReadinessBand.fair,
          ReadinessBand.low,
          ReadinessBand.fair,
          ReadinessBand.good,
          ReadinessBand.fair,
          ReadinessBand.fair,
          ReadinessBand.good,
          ReadinessBand.good,
          ReadinessBand.fair,
          ReadinessBand.low,
          ReadinessBand.fair,
          ReadinessBand.fair,
          ReadinessBand.fair,
          ReadinessBand.good,
          ReadinessBand.good,
          ReadinessBand.fair,
          ReadinessBand.fair,
          ReadinessBand.fair,
          ReadinessBand.good,
          ReadinessBand.fair,
          ReadinessBand.fair,
          ReadinessBand.fair,
          ReadinessBand.good,
          ReadinessBand.low,
          ReadinessBand.fair,
          ReadinessBand.fair,
          ReadinessBand.fair,
          ReadinessBand.good,
          ReadinessBand.good,
        ],
        points: _dailyPoints('2026-11-01', const [
          33,
          48,
          22,
          39,
          55,
          44,
          53,
          62,
          75,
          31,
          26,
          51,
          42,
          37,
          59,
          70,
          28,
          40,
          50,
          57,
          35,
          46,
          51,
          66,
          24,
          29,
          42,
          53,
          59,
          70,
        ]),
      ),
      TrendPeriod.sixMonths => RecoveryTrendSummary(
        fromDayKey: '2026-06-04',
        toDayKey: recoveryDayKey,
        today: 78,
        average: 66,
        goodDays: 96,
        fairDays: 72,
        lowDays: 12,
        points: _bucketPoints('2026-06-04', const [
          39,
          46,
          52,
          48,
          56,
          61,
          54,
          65,
          59,
          63,
          52,
          56,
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
