import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/hrv_sdnn.dart';
import 'package:heliolytics/data/models/trend_bands.dart';
import 'package:heliolytics/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/data/models/your_normal.dart';
import 'package:heliolytics/data/services/health/your_normal_service.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';

import 'trends_recovery_fixtures.dart';
import '../../../support/fixed_today.dart';

const metricDayKey = recoveryDayKey;

/// The OpenPencil's hand note line for every Trends metric row, one slot per period.
DayNotes trendsNotes() => const DayNotes(
  dayKey: metricDayKey,
  notes: {
    'trends.trends-hrv.day': 'steady at rest',
    'trends.trends-hrv.w': 'above baseline',
    'trends.trends-hrv.m': 'trending up',
    'trends.trends-hrv.6m': 'slow rise',
    'trends.trends-hrv-sdnn.w': 'in your range',
    'trends.trends-hrv-sdnn.m': 'in your range',
    'trends.trends-rhr.day': 'lower than usual',
    'trends.trends-rhr.w': 'settled',
    'trends.trends-rhr.m': 'two beats down',
    'trends.trends-rhr.6m': 'drifting down',
    'trends.trends-spo2.day': 'all night in range',
    'trends.trends-spo2.w': 'all in range',
    'trends.trends-spo2.m': 'steady oxygen',
    'trends.trends-spo2.6m': 'no dips',
    'trends.trends-breath.day': 'even all night',
    'trends.trends-breath.w': 'steady nights',
    'trends.trends-breath.m': 'even breathing',
    'trends.trends-breath.6m': 'stable',
    'trends.trends-temp.m': 'steady all month',
  },
);

/// The OpenPencil's hand note lines for the Load row: one on the day and one on the
/// month.
DayNotes loadNotes() => const DayNotes(
  dayKey: metricDayKey,
  notes: {
    'trends.trends-load.day': 'one hard run',
    'trends.trends-load.m': 'two big days',
  },
);

/// The OpenPencil's hand note line under the Calories Day rows.
DayNotes caloriesNotes() => const DayNotes(
  dayKey: metricDayKey,
  notes: {'trends.trends-calories.day': 'two sessions logged'},
);

/// The OpenPencil's hand notes for the Sleep hrs rows.
DayNotes sleepHrsNotes() => const DayNotes(
  dayKey: metricDayKey,
  notes: {
    'trends.trends-sleep-hrs.day': 'woke twice',
    'trends.trends-sleep-hrs.w': 'short Fridays',
    'trends.trends-sleep-hrs.m': 'short Fridays',
    'trends.trends-sleep-hrs.6m': 'steady for months',
  },
);

/// The OpenPencil's hand note for the In bed Day frame. Its range frames carry the
/// fixed note the view draws.
DayNotes inBedNotes() => const DayNotes(
  dayKey: metricDayKey,
  notes: {'trends.trends-in-bed.day': '25m awake'},
);

/// The OpenPencil's hand note line for the Avg HR row's Day frame.
DayNotes avgHrNotes() => const DayNotes(
  dayKey: metricDayKey,
  notes: {'trends.trends-avg-hr.day': '68 bpm across the day'},
);

/// The OpenPencil's hand note line for the Efficiency row's Day frame.
DayNotes efficiencyNotes() => const DayNotes(
  dayKey: metricDayKey,
  notes: {'trends.trends-efficiency.day': 'five percent awake'},
);

class MockYourNormalService extends Mock implements YourNormalService {}

/// The OpenPencil's usual bands. HRV comes from the info sheet (38–48 ms). RHR is
/// read from the band's place in the OpenPencil chart: the chart runs 40–70 bpm over
/// 130 px, so the band's top at 51 px below the top is 70 - 51/130 * 30 = 58.2
/// bpm and its bottom at 86 px is 70 - 86/130 * 30 = 50.2 bpm.
YourNormal yourNormalFixture() => const YourNormal(
  dayKey: metricDayKey,
  baseline: YourNormalBaseline(nights: 30, of: 30),
  signals: [
    YourNormalSignal(id: 'hrv', low: 38, high: 48),
    YourNormalSignal(id: 'rhr', low: 50, high: 58),
  ],
);

var _fallbackRegistered = false;

YourNormalService _yourNormalService() {
  final service = MockYourNormalService();
  when(
    () => service.fetchDay(any()),
  ).thenAnswer((_) async => yourNormalFixture());
  return service;
}

void _registerFallback() {
  if (_fallbackRegistered) return;
  registerFallbackValue(TrendPeriod.day);
  _fallbackRegistered = true;
}

/// Puts a controller loaded with the OpenPencil's sample data for one metric and
/// waits for its first load.
Future<TrendsController> metricController({
  required TrendsMetric metric,
  required TrendPeriod period,
  DayNotes? notes,
  bool measures = false,
  HrvMeasure hrvMeasure = HrvMeasure.rmssd,
  bool hrvNoMinutes = false,
  bool sdnnNoData = false,
  bool infoSheet = false,
}) async {
  final controller = metricControllerSync(
    metric: metric,
    period: period,
    notes: notes,
    measures: measures,
    hrvMeasure: hrvMeasure,
    hrvNoMinutes: hrvNoMinutes,
    sdnnNoData: sdnnNoData,
  );
  await controller.load();
  if (infoSheet) controller.showInfoSheet();
  return controller;
}

/// Puts a controller for a synchronous widget builder; its first load runs
/// from the controller's onInit hook.
TrendsController metricControllerSync({
  required TrendsMetric metric,
  required TrendPeriod period,
  bool measures = false,
  HrvMeasure hrvMeasure = HrvMeasure.rmssd,
  bool hrvNoMinutes = false,
  bool sdnnNoData = false,
  DayNotes? notes,
}) {
  _registerFallback();
  final service = MockTrendsService();
  when(
    () => service.hrvDay(any()),
  ).thenAnswer((_) async => hrvDayFixture(noMinutes: hrvNoMinutes));
  when(
    () => service.hrvTrend(
      dayKey: any(named: 'dayKey'),
      period: any(named: 'period'),
    ),
  ).thenAnswer(
    (invocation) async =>
        hrvTrendFixture(invocation.namedArguments[#period] as TrendPeriod),
  );
  when(() => service.rhrDay(any())).thenAnswer((_) async => rhrDayFixture());
  when(
    () => service.rhrTrend(
      dayKey: any(named: 'dayKey'),
      period: any(named: 'period'),
    ),
  ).thenAnswer(
    (invocation) async =>
        rhrTrendFixture(invocation.namedArguments[#period] as TrendPeriod),
  );
  when(
    () => service.heartRateDay(any()),
  ).thenAnswer((_) async => heartRateDayFixture());
  when(() => service.spo2Day(any())).thenAnswer((_) async => spo2DayFixture());
  when(
    () => service.spo2Trend(
      dayKey: any(named: 'dayKey'),
      period: any(named: 'period'),
    ),
  ).thenAnswer(
    (invocation) async =>
        spo2TrendFixture(invocation.namedArguments[#period] as TrendPeriod),
  );
  when(
    () => service.breathDay(any()),
  ).thenAnswer((_) async => breathDayFixture());
  when(
    () => service.breathTrend(
      dayKey: any(named: 'dayKey'),
      period: any(named: 'period'),
    ),
  ).thenAnswer(
    (invocation) async =>
        breathTrendFixture(invocation.namedArguments[#period] as TrendPeriod),
  );
  when(() => service.tempDay(any())).thenAnswer((_) async => tempDayFixture());
  when(
    () => service.tempTrend(
      dayKey: any(named: 'dayKey'),
      period: any(named: 'period'),
    ),
  ).thenAnswer(
    (invocation) async =>
        tempTrendFixture(invocation.namedArguments[#period] as TrendPeriod),
  );
  when(() => service.loadDay(any())).thenAnswer((_) async => loadDayFixture());
  when(
    () => service.caloriesDay(any()),
  ).thenAnswer((_) async => caloriesDayFixture());
  when(
    () => service.caloriesTrend(
      dayKey: any(named: 'dayKey'),
      period: any(named: 'period'),
    ),
  ).thenAnswer(
    (invocation) async =>
        caloriesTrendFixture(invocation.namedArguments[#period] as TrendPeriod),
  );
  when(
    () => service.loadTrend(
      dayKey: any(named: 'dayKey'),
      period: any(named: 'period'),
    ),
  ).thenAnswer(
    (invocation) async =>
        loadTrendFixture(invocation.namedArguments[#period] as TrendPeriod),
  );
  when(
    () => service.sleepHrsDay(any()),
  ).thenAnswer((_) async => sleepHrsDayFixture());
  when(
    () => service.sleepHrsTrend(
      dayKey: any(named: 'dayKey'),
      period: any(named: 'period'),
    ),
  ).thenAnswer(
    (invocation) async =>
        sleepHrsTrendFixture(invocation.namedArguments[#period] as TrendPeriod),
  );
  when(
    () => service.inBedDay(any()),
  ).thenAnswer((_) async => inBedDayFixture());
  when(
    () => service.inBedTrend(
      dayKey: any(named: 'dayKey'),
      period: any(named: 'period'),
    ),
  ).thenAnswer(
    (invocation) async =>
        inBedTrendFixture(invocation.namedArguments[#period] as TrendPeriod),
  );
  when(
    () => service.avgHrDay(any()),
  ).thenAnswer((_) async => avgHrDayFixture());
  when(
    () => service.efficiencyDay(any()),
  ).thenAnswer((_) async => efficiencyDayFixture());
  when(
    () => service.sdnn(
      dayKey: any(named: 'dayKey'),
      period: any(named: 'period'),
    ),
  ).thenAnswer(
    (invocation) async => sdnnFixture(
      invocation.namedArguments[#period] as TrendPeriod,
      noData: sdnnNoData,
    ),
  );

  final controller = TrendsController(
    service,
    notes: notesService(notes ?? trendsNotes()),
    dayKeys: fixedToday(metricDayKey),
    normal: _yourNormalService(),
  );
  controller.metric.value = metric;
  controller.period.value = period;
  controller.measuresVisible.value = measures;
  controller.hrvMeasure.value = hrvMeasure;
  Get.put(controller);
  return controller;
}

MetricDaySummary hrvDayFixture({bool noMinutes = false}) => MetricDaySummary(
  dayKey: metricDayKey,
  value: 52,
  average: 52.4,
  min: 38,
  max: 61,
  points: noMinutes ? 0 : 812,
  chart: [
    for (var index = 0; index < 120; index++)
      TrendChartPoint(
        x: 330 + index.toDouble(),
        value: 52 + _offsets[index % _offsets.length],
      ),
  ],
);

MetricTrendSummary hrvTrendFixture(TrendPeriod period) => switch (period) {
  TrendPeriod.day => throw ArgumentError('Day uses hrvDayFixture'),
  TrendPeriod.week => _trend(
    from: '2026-11-24',
    average: 47.4,
    today: 52,
    min: 37,
    max: 55,
    days: 7,
    line: const [45, 37, 44, 50, 52, 49, 52],
  ),
  TrendPeriod.month => _trend(
    from: '2026-11-01',
    average: 47.0,
    today: 52,
    min: 37,
    max: 58,
    days: 30,
    line: _wave(30, 47),
  ),
  TrendPeriod.sixMonths || TrendPeriod.year => _trend(
    from: '2026-06-04',
    average: 46.4,
    today: 52,
    min: 35,
    max: 61,
    days: 180,
    line: const [44, 46, 45, 47, 46, 48, 47, 49, 48, 47, 46, 46],
  ),
};

MetricDaySummary rhrDayFixture() => const MetricDaySummary(
  dayKey: metricDayKey,
  value: 54,
  baseline: 56.2,
  delta: -2.2,
);

MetricTrendSummary rhrTrendFixture(TrendPeriod period) => switch (period) {
  TrendPeriod.day => throw ArgumentError('Day uses rhrDayFixture'),
  TrendPeriod.week => _trend(
    from: '2026-11-24',
    average: 56.4,
    today: 54,
    min: 52,
    max: 61,
    days: 7,
    line: const [56, 54, 53, 55, 58, 57, 54],
  ),
  TrendPeriod.month => _trend(
    from: '2026-11-01',
    average: 56.2,
    today: 54,
    min: 52,
    max: 61,
    days: 30,
    line: _wave(30, 56),
  ),
  TrendPeriod.sixMonths || TrendPeriod.year => _trend(
    from: '2026-06-04',
    average: 56.6,
    today: 54,
    min: 50,
    max: 62,
    days: 180,
    line: const [56, 57, 56, 55, 56, 55, 54, 55, 56, 56, 57, 56],
  ),
};

MetricDaySummary heartRateDayFixture() => MetricDaySummary(
  dayKey: metricDayKey,
  value: 68,
  average: 68,
  min: 54,
  max: 142,
  points: 1024,
  latestAt: DateTime.utc(2026, 11, 30, 9, 2),
  chart: [
    for (var index = 0; index < 60; index++)
      TrendChartPoint(
        x: 330 + index.toDouble(),
        value: 68 + _offsets[index % _offsets.length] * 4,
      ),
  ],
);

MetricDaySummary spo2DayFixture() => MetricDaySummary(
  dayKey: metricDayKey,
  value: 97,
  average: 96.95,
  min: 94,
  max: 99,
  points: 356,
  chart: [
    for (var index = 0; index < 90; index++)
      TrendChartPoint(
        x: 30 + index.toDouble(),
        value: 96.5 + _offsets[index % _offsets.length] / 2,
      ),
  ],
);

MetricTrendSummary spo2TrendFixture(TrendPeriod period) => switch (period) {
  TrendPeriod.day => throw ArgumentError('Day uses spo2DayFixture'),
  TrendPeriod.week => _trend(
    from: '2026-11-24',
    average: 96.6,
    today: 97,
    min: 94,
    max: 99,
    days: 7,
    line: const [96, 97, 96, 95, 97, 97, 97],
  ),
  TrendPeriod.month => _trend(
    from: '2026-11-01',
    average: 96.4,
    today: 97,
    min: 94,
    max: 99,
    days: 30,
    line: _wave(30, 96),
  ),
  TrendPeriod.sixMonths || TrendPeriod.year => _trend(
    from: '2026-06-04',
    average: 96.2,
    today: 97,
    min: 93,
    max: 99,
    days: 180,
    line: const [
      96,
      96.4,
      96.2,
      95.8,
      96.1,
      96.5,
      96.3,
      95.9,
      96.2,
      96.6,
      96.4,
      96.2,
    ],
  ),
};

MetricDaySummary breathDayFixture() => MetricDaySummary(
  dayKey: metricDayKey,
  value: 14.2,
  average: 14.2,
  min: 12.8,
  max: 16.4,
  points: 402,
  chart: [
    for (var index = 0; index < 90; index++)
      TrendChartPoint(
        x: 30 + index.toDouble(),
        value: 14.2 + _offsets[index % _offsets.length] / 4,
      ),
  ],
);

MetricTrendSummary breathTrendFixture(TrendPeriod period) => switch (period) {
  TrendPeriod.day => throw ArgumentError('Day uses breathDayFixture'),
  TrendPeriod.week => _trend(
    from: '2026-11-24',
    average: 14.6,
    today: 14.2,
    min: 13.9,
    max: 16.1,
    days: 7,
    line: const [14.2, 14.5, 14.6, 14.9, 15.1, 14.7, 14.2],
  ),
  TrendPeriod.month => _trend(
    from: '2026-11-01',
    average: 14.7,
    today: 14.2,
    min: 13.8,
    max: 16.1,
    days: 30,
    line: _breathWave(30, 14.7),
  ),
  TrendPeriod.sixMonths || TrendPeriod.year => _trend(
    from: '2026-06-04',
    average: 14.8,
    today: 14.2,
    min: 12.8,
    max: 16.4,
    days: 180,
    line: const [
      14.4,
      14.8,
      14.6,
      14.2,
      14.5,
      14.9,
      14.7,
      14.3,
      14.6,
      15.0,
      14.8,
      14.6,
    ],
  ),
};

SdnnSummary sdnnFixture(TrendPeriod period, {bool noData = false}) =>
    SdnnSummary(
      fromDayKey: period == TrendPeriod.week ? '2026-11-24' : '2026-11-01',
      toDayKey: metricDayKey,
      rmssd: _trend(
        from: period == TrendPeriod.week ? '2026-11-24' : '2026-11-01',
        average: 47.0,
        today: 52,
        min: 37,
        max: 58,
        days: period == TrendPeriod.week ? 7 : 30,
        line: period == TrendPeriod.week
            ? const [45, 44, 47, 49, 48, 50, 52]
            : _wave(30, 47),
      ),
      summary: noData
          ? null
          : const HrvSdnn(
              todayMs: 41,
              avg7Ms: 39.9,
              avg30Ms: 39.7,
              days7: 7,
              days30: 30,
              usualLow7Ms: 32,
              usualHigh7Ms: 46,
              usualLow30Ms: 32,
              usualHigh30Ms: 46,
            ),
      points: [
        for (
          var index = 0;
          index < (period == TrendPeriod.week ? 7 : 30);
          index++
        )
          TrendPoint(
            fromDayKey: metricDayKey,
            toDayKey: metricDayKey,
            value: noData
                ? null
                : (period == TrendPeriod.week
                      ? _sdnnWeekLine
                      : _sdnnMonthLine)[index],
          ),
      ],
    );

MetricTrendSummary _trend({
  required String from,
  required double average,
  required double today,
  required double min,
  required double max,
  required int days,
  required List<double> line,
}) => MetricTrendSummary(
  fromDayKey: from,
  toDayKey: metricDayKey,
  today: today,
  average: average,
  min: min,
  max: max,
  daysWithData: days,
  points: [
    for (final value in line)
      TrendPoint(
        fromDayKey: metricDayKey,
        toDayKey: metricDayKey,
        value: value,
      ),
  ],
);

List<double> _wave(int days, double base) => [
  for (var index = 0; index < days; index++)
    base + _offsets[index % _offsets.length],
];

List<double> _breathWave(int days, double base) => [
  for (var index = 0; index < days; index++)
    base + _offsets[index % _offsets.length] * 0.2,
];

const _offsets = <double>[
  0,
  2,
  1,
  3,
  0,
  -1,
  1,
  2,
  0,
  -2,
  1,
  2,
  3,
  1,
  0,
  -1,
  -2,
  0,
  1,
  2,
];

/// The SDNN line the OpenPencil 7-day frame draws, in ms.
const _sdnnWeekLine = <double>[43, 40, 38, 42, 39, 36, 41];

/// The SDNN line the OpenPencil 30-day frame draws, in ms.
const _sdnnMonthLine = <double>[
  38, 41, 37, 44, 40, 35, 39, 42, 38, 45, //
  43, 34, 38, 40, 41, 36, 40, 44, 42, 38, //
  33, 38, 41, 43, 40, 38, 42, 39, 37, 41, //
];

TempDaySummary tempDayFixture() => TempDaySummary(
  minute: MetricDaySummary(
    dayKey: metricDayKey,
    value: 0.1,
    average: 32.88,
    min: 31.6,
    max: 34.05,
    points: 90,
    baseline: 0,
    // The strap is off from 06:30 to 07:30.
    chart: [
      for (var index = 0; index < 90; index++)
        TrendChartPoint(
          x: (index < 60 ? 330 : 390) + index.toDouble(),
          value: 32 + index / 100,
        ),
    ],
  ),
  nightsInRange: 24,
);

MetricTrendSummary tempTrendFixture(TrendPeriod period) => switch (period) {
  TrendPeriod.day => throw ArgumentError('Day uses tempDayFixture'),
  TrendPeriod.week => _bandedTrend(
    from: '2026-11-24',
    average: 0.171,
    today: 0.2,
    min: -0.6,
    max: 0.6,
    days: 7,
    dailyValues: const [0.1, 0.2, -0.6, 0.3, 0.6, 0.4, 0.2],
    line: const [0.1, 0.2, -0.6, 0.3, 0.6, 0.4, 0.2],
  ),
  TrendPeriod.month => _bandedTrend(
    from: '2026-11-01',
    average: 0.1,
    today: 0.1,
    min: -0.6,
    max: 0.6,
    days: 30,
    dailyValues: _monthTempValues(),
    line: [for (final value in _monthTempValues()) value ?? 0],
  ),
  TrendPeriod.sixMonths || TrendPeriod.year => _bandedTrend(
    from: '2026-06-04',
    average: 0.1,
    today: 0.2,
    min: -0.6,
    max: 0.6,
    days: 180,
    dailyValues: _sixMonthTempValues(),
    line: const [
      0.1,
      0.1,
      0.61,
      0.1,
      0.1,
      -0.59,
      0.1,
      0.1,
      0.61,
      0.1,
      0.1,
      0.1,
    ],
  ),
};

/// Thirty days with 24 in range, 5 high and 1 low, matching the OpenPencil tiles.
List<double?> _monthTempValues() {
  final values = List<double?>.filled(30, 0.1);
  for (final index in const [0, 1, 4, 5, 17]) {
    values[index] = 0.6;
  }
  values[10] = -0.6;
  return values;
}

/// 180 days whose twelve buckets read good, good, high, good, good, low,
/// good, good, high, good, good, good. The day counts stay 149 in range,
/// 23 high and 8 low like the OpenPencil tiles.
List<double?> _sixMonthTempValues() {
  final values = <double?>[
    ...List<double>.filled(6, 0.1),
    ...List<double>.filled(9, 0.51),
    ...List<double>.filled(15, 0.1),
    ...List<double>.filled(8, 0.1),
    ...List<double>.filled(7, 1.2),
    ...List<double>.filled(15, 0.1),
    ...List<double>.filled(15, 0.1),
    ...List<double>.filled(8, -1.2),
    ...List<double>.filled(7, 0.1),
    ...List<double>.filled(15, 0.1),
    ...List<double>.filled(15, 0.1),
    ...List<double>.filled(8, 0.1),
    ...List<double>.filled(7, 1.2),
    ...List<double>.filled(45, 0.1),
  ];
  return values;
}

SleepMetricDaySummary sleepHrsDayFixture() => SleepMetricDaySummary(
  metric: const MetricDaySummary(
    dayKey: metricDayKey,
    value: 468,
    average: 444,
    delta: 24,
  ),
  night: SleepNightRows(
    score: 86,
    lightsOutAt: DateTime.utc(2026, 11, 30, 17, 28),
    wokeAt: DateTime.utc(2026, 12, 1, 1, 14),
    efficiencyPct: 95,
    inBedMins: 492,
  ),
);

MetricTrendSummary sleepHrsTrendFixture(TrendPeriod period) => switch (period) {
  TrendPeriod.day => throw ArgumentError('Day uses sleepHrsDayFixture'),
  TrendPeriod.week => _bandedTrend(
    from: '2026-11-24',
    average: 444,
    today: 468,
    min: 360,
    max: 510,
    days: 7,
    dailyValues: const [450, 440, 400, 390, 500, 510, 468],
    line: const [428.6, 450, 401.8, 364.3, 492.9, 471.4, 433.9],
  ),
  TrendPeriod.month => _bandedTrend(
    from: '2026-11-01',
    average: 444,
    today: 468,
    min: 300,
    max: 541,
    days: 30,
    dailyValues: _monthSleepValues(),
    line: _monthSleepLine,
  ),
  TrendPeriod.sixMonths || TrendPeriod.year => _bandedTrend(
    from: '2026-06-04',
    average: 444,
    today: 468,
    min: 396,
    max: 471,
    days: 180,
    dailyValues: _sixMonthSleepValues(),
    line: const [
      417.9,
      450,
      423.2,
      460.7,
      471.4,
      412.5,
      444.6,
      460.7,
      428.6,
      450,
      396.4,
      460.7,
    ],
  ),
};

/// The size in minutes of a day in each of the OpenPencil's three bands.
double _sleepBand(TrendBand band) => switch (band) {
  TrendBand.good => 500,
  TrendBand.fair => 450,
  TrendBand.low => 400,
};

/// Thirty days matching the OpenPencil tiles (8 long, 13 in band, 9 short). Its dots
/// follow the OpenPencil strip except for the three dots the OpenPencil draws in a band its
/// own tiles do not count.
List<double?> _monthSleepValues() {
  const bands = [
    TrendBand.low,
    TrendBand.low,
    TrendBand.low,
    TrendBand.good,
    TrendBand.low,
    TrendBand.low,
    TrendBand.good,
    TrendBand.fair,
    TrendBand.fair,
    TrendBand.good,
    TrendBand.low,
    TrendBand.fair,
    TrendBand.fair,
    TrendBand.low,
    TrendBand.good,
    TrendBand.fair,
    TrendBand.fair,
    TrendBand.good,
    TrendBand.fair,
    TrendBand.low,
    TrendBand.good,
    TrendBand.fair,
    TrendBand.fair,
    TrendBand.good,
    TrendBand.fair,
    TrendBand.fair,
    TrendBand.fair,
    TrendBand.low,
    TrendBand.good,
    TrendBand.fair,
  ];
  return [for (final band in bands) _sleepBand(band)];
}

const List<double> _monthSleepLine = [
  358.9,
  433.9,
  332.1,
  482.1,
  391.1,
  300,
  466.1,
  417.9,
  369.6,
  508.9,
  348.2,
  450,
  407.1,
  310.7,
  482.1,
  433.9,
  358.9,
  541.1,
  391.1,
  332.1,
  466.1,
  417.9,
  369.6,
  530.4,
  358.9,
  450,
  407.1,
  300,
  492.9,
  444.6,
];

/// 180 days whose twelve buckets read fair ten times, good once and low once,
/// with the OpenPencil tile counts (44 long, 79 in band, 57 short).
List<double?> _sixMonthSleepValues() {
  final values = <double?>[];
  for (var bucket = 0; bucket < 12; bucket++) {
    if (bucket == 4) {
      values.addAll(List<double>.filled(15, 500));
    } else if (bucket == 10) {
      values.addAll(List<double>.filled(15, 400));
    } else if (bucket == 0) {
      values.addAll([
        ...List<double>.filled(2, 500),
        ...List<double>.filled(7, 450),
        ...List<double>.filled(6, 400),
      ]);
    } else {
      values.addAll([
        ...List<double>.filled(3, 500),
        ...List<double>.filled(8, 450),
        ...List<double>.filled(4, 400),
      ]);
    }
  }
  return values;
}

SleepMetricDaySummary inBedDayFixture() => const SleepMetricDaySummary(
  metric: MetricDaySummary(
    dayKey: metricDayKey,
    value: 492,
    average: 486,
    delta: 6,
  ),
  night: SleepNightRows(
    asleepMins: 466,
    awakeMins: 25,
    inBedMins: 492,
    efficiencyPct: 95,
  ),
);

MetricTrendSummary inBedTrendFixture(TrendPeriod period) => switch (period) {
  TrendPeriod.day => throw ArgumentError('Day uses inBedDayFixture'),
  TrendPeriod.week => _bandedTrend(
    from: '2026-11-24',
    average: 486,
    today: 492,
    min: 400,
    max: 530,
    days: 7,
    dailyValues: const [450, 500, 460, 400, 510, 520, 492],
    line: const [466.1, 492.9, 444.6, 407.1, 530.4, 514.3, 487.5],
  ),
  TrendPeriod.month => _bandedTrend(
    from: '2026-11-01',
    average: 486,
    today: 492,
    min: 400,
    max: 530,
    days: 30,
    dailyValues: _monthInBedValues(),
    line: _monthInBedLine,
  ),
  TrendPeriod.sixMonths || TrendPeriod.year => _bandedTrend(
    from: '2026-06-04',
    average: 486,
    today: 492,
    min: 400,
    max: 530,
    days: 180,
    dailyValues: _sixMonthInBedValues(),
    line: const [
      471.4,
      492.9,
      428.6,
      503.6,
      514.3,
      455.4,
      482.1,
      508.9,
      466.1,
      487.5,
      412.5,
      508.9,
    ],
  ),
};

const List<double> _monthInBedLine = [
  391.1,
  417.9,
  358.9,
  466.1,
  407.1,
  348.2,
  450,
  433.9,
  391.1,
  482.1,
  369.6,
  444.6,
  417.9,
  358.9,
  466.1,
  433.9,
  396.4,
  508.9,
  407.1,
  358.9,
  455.4,
  417.9,
  385.7,
  492.9,
  369.6,
  433.9,
  417.9,
  348.2,
  482.1,
  450,
];

/// Thirty days matching the OpenPencil tiles (14 long, 11 in band, 5 short). Its dots
/// differ where the OpenPencil strip's own bands cannot add up to those tiles.
List<double?> _monthInBedValues() {
  const bands = [
    TrendBand.low,
    TrendBand.fair,
    TrendBand.low,
    TrendBand.fair,
    TrendBand.fair,
    TrendBand.low,
    TrendBand.fair,
    TrendBand.fair,
    TrendBand.low,
    TrendBand.good,
    TrendBand.low,
    TrendBand.fair,
    TrendBand.fair,
    TrendBand.good,
    TrendBand.fair,
    TrendBand.fair,
    TrendBand.fair,
    TrendBand.good,
    TrendBand.fair,
    TrendBand.good,
    TrendBand.good,
    TrendBand.good,
    TrendBand.good,
    TrendBand.good,
    TrendBand.good,
    TrendBand.good,
    TrendBand.good,
    TrendBand.good,
    TrendBand.good,
    TrendBand.good,
  ];
  return [for (final band in bands) _sleepBand(band)];
}

/// 180 days whose twelve buckets read good eight times and fair four times,
/// with the OpenPencil tile counts (86 long, 66 in band, 28 short).
List<double?> _sixMonthInBedValues() {
  final values = <double?>[];
  for (var bucket = 0; bucket < 12; bucket++) {
    if (const {0, 1, 3, 4, 6, 7, 9, 10}.contains(bucket)) {
      values.addAll([
        ...List<double>.filled(9, 500),
        ...List<double>.filled(6, 450),
      ]);
    } else if (bucket == 2 || bucket == 5) {
      values.addAll([
        ...List<double>.filled(5, 500),
        ...List<double>.filled(2, 450),
        ...List<double>.filled(8, 400),
      ]);
    } else if (bucket == 8) {
      values.addAll([
        ...List<double>.filled(4, 500),
        ...List<double>.filled(11, 400),
      ]);
    } else {
      values.addAll([
        ...List<double>.filled(14, 450),
        ...List<double>.filled(1, 400),
      ]);
    }
  }
  return values;
}

MetricTrendSummary _bandedTrend({
  required String from,
  required double average,
  required double today,
  required double min,
  required double max,
  required int days,
  required List<double?> dailyValues,
  required List<double> line,
}) => MetricTrendSummary(
  fromDayKey: from,
  toDayKey: metricDayKey,
  today: today,
  average: average,
  min: min,
  max: max,
  daysWithData: days,
  points: [
    for (final value in line)
      TrendPoint(
        fromDayKey: metricDayKey,
        toDayKey: metricDayKey,
        value: value,
      ),
  ],
  dailyValues: dailyValues,
);

LoadDaySummary loadDayFixture() => const LoadDaySummary(
  metric: MetricDaySummary(
    dayKey: metricDayKey,
    value: 12.4,
    baseline: 9.8,
    delta: 2.6,
  ),
  steps: 11240,
  zones1to3Sec: 7500,
  zones4to5Sec: 1080,
);

MetricTrendSummary loadTrendFixture(TrendPeriod period) => switch (period) {
  TrendPeriod.day => throw ArgumentError('Day uses loadDayFixture'),
  TrendPeriod.week => _loadTrend(
    from: '2026-11-24',
    average: 10.6,
    dailyValues: const [9, 8, 15, 2.6, 10, 14.2, 12.4],
    points: const [6.5, 4.4, 8.1, 10.6, 7.0, 8.7, 12.4],
  ),
  TrendPeriod.month => _loadTrend(
    from: '2026-11-01',
    average: 9.8,
    dailyValues: const [
      2.6,
      9,
      9,
      9,
      2.6,
      9,
      2.6,
      9,
      2.6,
      9,
      15,
      9,
      9,
      9,
      15,
      9,
      9,
      15,
      2.6,
      9,
      2.6,
      9,
      15,
      9,
      9,
      15,
      2.6,
      9,
      15,
      12.4,
    ],
    points: const [
      2.6,
      6.1,
      4.4,
      8.1,
      2.9,
      5.1,
      9.0,
      7.0,
      3.6,
      5.9,
      10.2,
      7.6,
      4.4,
      6.5,
      8.7,
      5.1,
      7.3,
      11.0,
      8.5,
      5.9,
      3.9,
      7.3,
      9.5,
      6.5,
      4.4,
      8.1,
      10.6,
      7.0,
      8.7,
      12.4,
    ],
  ),
  TrendPeriod.sixMonths || TrendPeriod.year => _loadTrend(
    from: '2026-06-04',
    average: 9.1,
    dailyValues: _sixMonthLoadValues(),
    points: const [
      2.6,
      4.4,
      5.1,
      7.0,
      10.2,
      4.4,
      5.1,
      11.0,
      3.9,
      9.5,
      8.1,
      12.4,
    ],
  ),
};

MetricTrendSummary _loadTrend({
  required String from,
  required double average,
  required List<double?> dailyValues,
  required List<double> points,
}) => MetricTrendSummary(
  fromDayKey: from,
  toDayKey: metricDayKey,
  today: 12.4,
  average: average,
  min: 2.6,
  max: 16,
  daysWithData: dailyValues.length,
  points: [
    for (final value in points)
      TrendPoint(
        fromDayKey: metricDayKey,
        toDayKey: metricDayKey,
        value: value,
      ),
  ],
  dailyValues: dailyValues,
);

/// 180 days whose twelve buckets read easy, steady, steady, hard, easy,
/// steady, hard, steady, steady, steady, hard and steady. The day counts stay
/// 34 hard, 102 steady and 44 easy like the OpenPencil tiles.
List<double?> _sixMonthLoadValues() => [
  ..._loadBucket(low: 15),
  ..._loadBucket(fair: 13, low: 2),
  ..._loadBucket(fair: 13, low: 2),
  ..._loadBucket(good: 12, fair: 3),
  ..._loadBucket(low: 15),
  ..._loadBucket(fair: 13, low: 2),
  ..._loadBucket(good: 12, fair: 3),
  ..._loadBucket(fair: 13, low: 2),
  ..._loadBucket(fair: 13, low: 2),
  ..._loadBucket(fair: 13, low: 2),
  ..._loadBucket(good: 10, fair: 5, fairValue: 10),
  ..._loadBucket(fair: 12, low: 2, tail: 12.4),
];

List<double?> _loadBucket({
  int good = 0,
  int fair = 0,
  double fairValue = 9,
  int low = 0,
  double? tail,
}) => [
  ...List<double>.filled(good, 16),
  ...List<double>.filled(fair, fairValue),
  ...List<double>.filled(low, 2.6),
  if (tail != null) tail,
];

CaloriesDaySummary caloriesDayFixture() => const CaloriesDaySummary(
  metric: MetricDaySummary(
    dayKey: metricDayKey,
    value: 540,
    average: 412,
    delta: 128,
  ),
  workoutCount: 2,
  dayTotalKcal: 2480,
  workouts: [
    WorkoutCalories(sportName: 'Running', kcal: 412),
    WorkoutCalories(sportName: 'Yoga', kcal: 128),
  ],
);

MetricTrendSummary caloriesTrendFixture(TrendPeriod period) => switch (period) {
  TrendPeriod.day => throw ArgumentError('Day uses caloriesDayFixture'),
  TrendPeriod.week => _bandedTrend(
    from: '2026-11-24',
    average: 442,
    today: 578,
    min: 286,
    max: 578,
    days: 7,
    dailyValues: _weekCaloriesValues(),
    line: const [286, 487, 402, 529, 450, 365, 578],
  ),
  TrendPeriod.month => _bandedTrend(
    from: '2026-11-01',
    average: 412,
    today: 540,
    min: 125,
    max: 575,
    days: 30,
    dailyValues: _monthCaloriesValues(),
    line: [for (final value in _monthCaloriesValues()) value ?? 0],
  ),
  TrendPeriod.sixMonths || TrendPeriod.year => _bandedTrend(
    from: '2026-06-04',
    average: 432,
    today: 578,
    min: 100,
    max: 578,
    days: 180,
    dailyValues: _sixMonthCaloriesValues(),
    line: const [268, 463, 292, 480, 519, 451, 280, 470, 548, 390, 554, 532],
  ),
};

/// Seven days with 2 big days, 4 in band and 1 low, matching the OpenPencil tiles.
List<double?> _weekCaloriesValues() => const [
  286,
  487,
  402,
  529,
  450,
  365,
  578,
];

/// Thirty days whose bands follow the OpenPencil dot strip and whose bars keep the
/// OpenPencil heights: 13 big days, 15 in band and 2 low.
List<double?> _monthCaloriesValues() => const [
  125,
  300,
  300,
  500,
  159,
  320,
  500,
  330,
  300,
  505,
  320,
  510,
  310,
  330,
  500,
  320,
  505,
  330,
  510,
  320,
  300,
  500,
  505,
  330,
  315,
  500,
  560,
  340,
  505,
  575,
];

/// 180 days whose twelve buckets read low, fair, low, fair, good, fair, low,
/// fair, good, fair, good, good. The day counts stay 52 big, 78 in band and
/// 50 low like the OpenPencil tiles.
List<double?> _sixMonthCaloriesValues() => [
  ...List<double>.filled(15, 268),
  ...List<double>.filled(14, 480),
  225,
  ...List<double>.filled(15, 292),
  ...List<double>.filled(14, 498),
  225,
  ...List<double>.filled(13, 530),
  450,
  450,
  ...List<double>.filled(14, 467),
  225,
  ...List<double>.filled(15, 280),
  ...List<double>.filled(14, 487.5),
  225,
  ...List<double>.filled(13, 560),
  470,
  470,
  ...List<double>.filled(14, 402),
  225,
  ...List<double>.filled(13, 578),
  400,
  400,
  ...List<double>.filled(12, 540),
  578,
  460,
  460,
];

/// The OpenPencil's Avg HR day line, read from the frame's chart path: 30 points
/// mapped through the frame's own 58.08 to 79.62 bpm domain.
const _avgHrLine = <double>[
  66.92,
  66.73,
  67.31,
  67.69,
  68.27,
  67.88,
  67.50,
  68.27,
  69.04,
  68.65,
  69.81,
  69.62,
  68.27,
  67.69,
  68.65,
  70.19,
  71.35,
  70.77,
  69.04,
  68.27,
  67.88,
  69.23,
  70.58,
  69.81,
  68.65,
  68.27,
  69.62,
  71.73,
  70.38,
  69.23,
];

AvgHrDaySummary avgHrDayFixture() => AvgHrDaySummary(
  metric: MetricDaySummary(
    dayKey: metricDayKey,
    value: 68,
    average: 68,
    min: 48,
    max: 176,
    points: 1280,
    chart: [
      for (var index = 0; index < _avgHrLine.length; index++)
        TrendChartPoint(x: 330 + index.toDouble(), value: _avgHrLine[index]),
    ],
  ),
  chip: AvgHrChip.normal,
  mean: 70,
);

SleepMetricDaySummary efficiencyDayFixture() => const SleepMetricDaySummary(
  metric: MetricDaySummary(dayKey: metricDayKey, value: 95),
  night: SleepNightRows(
    asleepMins: 466,
    awakeMins: 25,
    inBedMins: 492,
    deepPlusRemMins: 210,
    efficiencyPct: 95,
  ),
  chip: EfficiencyChip.good,
);
