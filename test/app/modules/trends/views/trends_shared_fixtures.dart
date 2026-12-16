import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';

import 'trends_metric_fixtures.dart';
import 'trends_recovery_fixtures.dart';
import '../../../../support/fixed_today.dart';

/// The data behind each shared Trends state.
enum SharedScenario {
  dayNoReading,
  daySummaryOnly,
  seriesError,
  noDayData,
  trendEmpty,
  trendError,
  pageError,
  pageLoading,
  trendLoading,
  unknown,
  infoSheet,
}

/// A controller whose HRV row is in [scenario]. The openpencil frames draw every
/// shared state with HRV.
TrendsController sharedControllerSync({
  required SharedScenario scenario,
  TrendPeriod period = TrendPeriod.day,
  bool infoSheet = false,
}) {
  final service = MockTrendsService();
  switch (scenario) {
    case SharedScenario.dayNoReading:
      when(
        () => service.hrvDay(any()),
      ).thenAnswer((_) async => _day(value: null));
    case SharedScenario.daySummaryOnly:
      when(
        () => service.hrvDay(any()),
      ).thenAnswer((_) async => _day(value: 52, average: 52));
    case SharedScenario.seriesError:
      when(() => service.hrvDay(any())).thenAnswer(
        (_) async => _day(value: 52, average: 52, seriesFailed: true),
      );
    case SharedScenario.noDayData:
      when(
        () => service.hrvDay(any()),
      ).thenAnswer((_) async => _day(hasDay: false));
    case SharedScenario.infoSheet:
      when(() => service.hrvDay(any())).thenAnswer(
        (_) async => _day(
          value: 52,
          average: 52,
          min: 38,
          max: 66,
          points: 412,
          chart: _openPencilMinuteChart(),
        ),
      );
    case SharedScenario.trendEmpty:
      when(
        () => service.hrvTrend(
          dayKey: any(named: 'dayKey'),
          period: any(named: 'period'),
        ),
      ).thenAnswer((_) async => _emptyTrend(period));
    case SharedScenario.trendError:
      when(
        () => service.hrvTrend(
          dayKey: any(named: 'dayKey'),
          period: any(named: 'period'),
        ),
      ).thenAnswer((_) async => throw Exception('offline'));
    case SharedScenario.trendLoading:
      final pending = Completer<MetricTrendSummary>();
      when(
        () => service.hrvTrend(
          dayKey: any(named: 'dayKey'),
          period: any(named: 'period'),
        ),
      ).thenAnswer((_) => pending.future);
    case SharedScenario.pageError:
      when(
        () => service.hrvDay(any()),
      ).thenAnswer((_) async => throw Exception('offline'));
    case SharedScenario.pageLoading:
      final pending = Completer<MetricDaySummary>();
      when(() => service.hrvDay(any())).thenAnswer((_) => pending.future);
    case SharedScenario.unknown:
      break;
  }

  when(
    () => service.sdnn(
      dayKey: any(named: 'dayKey'),
      period: any(named: 'period'),
    ),
  ).thenAnswer(
    (invocation) async =>
        sdnnFixture(invocation.namedArguments[#period] as TrendPeriod),
  );

  final normal = MockYourNormalService();
  when(
    () => normal.fetchDay(any()),
  ).thenAnswer((_) async => yourNormalFixture());

  final controller = TrendsController(
    service,
    notes: notesService(),
    dayKeys: fixedToday(metricDayKey),
    normal: normal,
    initialMetric: scenario == SharedScenario.unknown ? 'skin_temp_v2' : null,
  );
  controller.metric.value = TrendsMetric.hrv;
  controller.period.value = period;
  Get.put(controller);
  if (infoSheet) controller.showInfoSheet();
  return controller;
}

MetricDaySummary _day({
  double? value = 52,
  double? average = 52,
  double? min,
  double? max,
  bool hasDay = true,
  bool seriesFailed = false,
  int points = 0,
  List<TrendChartPoint> chart = const [],
}) => MetricDaySummary(
  dayKey: metricDayKey,
  value: value,
  average: average,
  min: min,
  max: max,
  points: points,
  chart: chart,
  hasDay: hasDay,
  seriesFailed: seriesFailed,
);

MetricTrendSummary _emptyTrend(TrendPeriod period) => MetricTrendSummary(
  fromDayKey: period.fromDayKey(metricDayKey),
  toDayKey: metricDayKey,
);

/// A minute line across the whole day, close to the OpenPencil info-sheet chart.
List<TrendChartPoint> _openPencilMinuteChart() => [
  for (var index = 0; index < 144; index++)
    TrendChartPoint(
      x: index * 10,
      value:
          52 +
          switch (index % 12) {
            0 => 0,
            1 => 4,
            2 => 6,
            3 => 2,
            4 => -3,
            5 => -6,
            6 => -2,
            7 => 3,
            8 => 5,
            9 => 1,
            10 => -5,
            _ => -2,
          },
    ),
];
