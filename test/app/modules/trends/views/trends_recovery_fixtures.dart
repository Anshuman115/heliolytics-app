import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/models/verdict.dart';
import 'package:heliolytics/app/data/models/year_trend.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import '../../../../support/fixed_today.dart';

const recoveryDayKey = '2026-11-30';

/// The OpenPencil's hand note line for the Recovery range frames.
const recoveryNotes = DayNotes(
  dayKey: recoveryDayKey,
  notes: {
    'trends.trends-recovery.w': '3 days off normal',
    'trends.trends-recovery.m': '15 good days',
    'trends.trends-recovery.6m': 'a steady climb',
    'trends.trends-recovery.y': 'a steady year',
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

/// Puts a controller loaded with the OpenPencil's Recovery sample data.
///
/// The year frame can be drawn sparse, failed or still loading, and its
/// controller can be told the app is showing a saved copy.
TrendsController recoveryController(
  TrendPeriod period, {
  bool sparse = false,
  Object? yearError,
  Completer<RecoveryYearSummary>? yearPending,
  ConnectivityState? connectivity,
  RecoveryDaySummary? day,
}) {
  final service = MockTrendsService();
  when(() => service.recoveryYear(now: any(named: 'now'))).thenAnswer((
    _,
  ) async {
    if (yearError != null) throw yearError;
    if (yearPending != null) return yearPending.future;
    return recoveryYearFixture(sparse: sparse);
  });
  if (period == TrendPeriod.year) {
    // The year frame loads only the year route.
  } else if (period == TrendPeriod.day) {
    when(
      () => service.recoveryDay(any()),
    ).thenAnswer((_) async => day ?? recoveryDayFixture());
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
    connectivity: connectivity,
    dayKeys: fixedToday(recoveryDayKey),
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
      TrendPeriod.sixMonths || TrendPeriod.year => RecoveryTrendSummary(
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

/// The OpenPencil year frame's 52 weekly averages, read from its bar heights: the
/// 35 px bar is week 29's 54 and the 126 px bar is week 11's 79.
const List<double> _yearAverages = [
  61.72, 65.88, 70.03, 74.18, 68.09, 71.97,
  75.85, 69.48, 72.80, 76.12, 78.89, 71.69,
  74.46, 76.68, 68.92, 71.14, 72.80, 74.74,
  66.15, 67.82, 69.48, 60.89, 62.28, 63.94,
  65.60, 57.29, 59.23, 61.45, 53.69, 55.91,
  58.68, 61.45, 54.52, 57.85, 61.17, 54.80,
  58.68, 62.55, 66.43, 60.62, 64.77, 68.92,
  63.11, 67.26, 71.42, 75.57, 69.48, 73.08,
  76.68, 70.03, 73.08, 76.95,
];

/// The weeks the sparse frame keeps: 19 of the 52.
const Set<int> _sparseWeeks = {
  28, 29, 31, 32, 33, 35, 36, 37, 38, 40, 41, 42, 44, 45, 46, 47, 49, 50, 51,
};

/// The year frame's data: a full year of weekly averages, or the sparse one
/// with 19 weeks and the rest empty.
RecoveryYearSummary recoveryYearFixture({bool sparse = false}) =>
    RecoveryYearSummary(
      today: 78,
      trend: YearTrend(
        metricId: 'hrv',
        range: 'year',
        fromDayKey: '2025-12-01',
        toDayKey: '2026-11-30',
        counts: sparse
            ? const YearTrendCounts(good: 9, fair: 8, low: 2)
            : const YearTrendCounts(good: 28, fair: 19, low: 5),
        points: [
          for (var index = 0; index < _yearAverages.length; index++)
            YearTrendPoint(
              weekStart: shiftDayKey('2025-12-01', index * 7),
              avg: sparse && !_sparseWeeks.contains(index)
                  ? null
                  : _yearAverages[index],
              daysWithData: sparse && !_sparseWeeks.contains(index) ? 0 : 7,
            ),
        ],
      ),
    );
