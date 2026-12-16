import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/hrv_sdnn.dart';
import 'package:heliolytics/app/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/models/your_normal.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import '../../../../support/fixed_today.dart';

const _dayKey = '2026-11-30';

class _MockTrendsService extends Mock implements TrendsService {}
class _MockYourNormalService extends Mock implements YourNormalService {}

class _MockNotesService extends Mock implements NotesService {}

NotesService _stubNotes() {
  final notes = _MockNotesService();
  when(() => notes.fetchDay(any())).thenAnswer(
    (_) async => const DayNotes(dayKey: _dayKey),
  );
  return notes;
}

void main() {
  setUpAll(() => registerFallbackValue(TrendPeriod.day));

  group('HRV', () {
    test('the day state reports the hero, stats and points', () async {
      final service = _MockTrendsService();
      when(() => service.hrvDay(any())).thenAnswer(
        (_) async => const MetricDaySummary(
          dayKey: _dayKey,
          value: 52,
          average: 52.4,
          min: 38,
          max: 61,
          points: 812,
          chart: [TrendChartPoint(x: 330, value: 52)],
        ),
      );

      final controller = await _load(
        service,
        TrendsMetric.hrv,
        TrendPeriod.day,
      );

      expect(controller.screenState, TrendsScreenState.hrvDay);
      expect(controller.status.value, LoadStatus.ready);
      expect(controller.hrvTodayText, '52');
      expect(controller.hrvDayAverageText, '52');
      expect(controller.hrvDayMinText, '38');
      expect(controller.hrvDayMaxText, '61');
      expect(controller.hrvDayPointsText, '812');
    });

    test('a day without minute samples is the no-minutes state', () async {
      final service = _MockTrendsService();
      when(() => service.hrvDay(any())).thenAnswer(
        (_) async => const MetricDaySummary(dayKey: _dayKey, value: 52),
      );

      final controller = await _load(
        service,
        TrendsMetric.hrv,
        TrendPeriod.day,
      );

      expect(controller.screenState, TrendsScreenState.daySummaryOnly);
      expect(controller.hrvTodayText, '52');
    });

    test('the info sheet is a state over the day frame', () async {
      final service = _MockTrendsService();
      when(() => service.hrvDay(any())).thenAnswer(
        (_) async => const MetricDaySummary(
          dayKey: _dayKey,
          value: 52,
          points: 1,
          chart: [TrendChartPoint(x: 330, value: 52)],
        ),
      );

      final controller = await _load(
        service,
        TrendsMetric.hrv,
        TrendPeriod.day,
      );
      controller.showInfoSheet();

      expect(controller.screenState, TrendsScreenState.hrvInfoSheet);

      controller.hideInfoSheet();
      expect(controller.screenState, TrendsScreenState.hrvDay);
    });

    test('the W, M and 6M states carry their averages and spreads', () async {
      final service = _MockTrendsService();
      _stubHrvRanges(service);
      _stubSdnn(service);

      final controller = await _load(
        service,
        TrendsMetric.hrv,
        TrendPeriod.week,
      );

      expect(controller.screenState, TrendsScreenState.hrvWeek);
      expect(controller.hrvRangeAverageText, '47.4');
      expect(controller.hrvRangeTodayText, '52');
      expect(controller.hrvRangeMinText, '37');
      expect(controller.hrvRangeMaxText, '55');
      expect(controller.hrvRangeDaysText, '7');

      await controller.selectPeriod(TrendPeriod.month);
      expect(controller.screenState, TrendsScreenState.hrvMonth);
      expect(controller.hrvRangeAverageText, '47.0');
      expect(controller.hrvRangeMaxText, '58');
      expect(controller.hrvRangeDaysText, '30');

      await controller.selectPeriod(TrendPeriod.sixMonths);
      expect(controller.screenState, TrendsScreenState.hrvSixMonths);
      expect(controller.hrvRangeAverageText, '46.4');
      expect(controller.hrvRangeDaysText, '180');
    });
  });

  group('Your normal bands', () {
    test('the served signals set the HRV and RHR bands', () async {
      final service = _MockTrendsService();
      when(() => service.hrvDay(any())).thenAnswer(
        (_) async => const MetricDaySummary(
          dayKey: _dayKey,
          value: 52,
          points: 1,
          chart: [TrendChartPoint(x: 0, value: 52)],
        ),
      );
      final normal = _MockYourNormalService();
      when(() => normal.fetchDay(any())).thenAnswer(
        (_) async => const YourNormal(
          dayKey: _dayKey,
          baseline: YourNormalBaseline(nights: 30, of: 30),
          signals: [
            YourNormalSignal(id: 'hrv', low: 38.4, high: 48.4),
            YourNormalSignal(id: 'rhr', low: 50, high: 58),
          ],
        ),
      );

      final controller = await _load(
        service,
        TrendsMetric.hrv,
        TrendPeriod.day,
        normal: normal,
      );

      expect(controller.yourNormal.value, isNotNull);
      expect(controller.hrvBandLow, 38.4);
      expect(controller.hrvBandHigh, 48.4);
      expect(controller.rhrBandLow, 50);
      expect(controller.rhrBandHigh, 58);
      expect(controller.hrvRangeText, '38–48 ms');
    });

    test('a failed range fetch leaves no band and keeps the page', () async {
      final service = _MockTrendsService();
      when(() => service.hrvDay(any())).thenAnswer(
        (_) async => const MetricDaySummary(
          dayKey: _dayKey,
          value: 52,
          points: 1,
          chart: [TrendChartPoint(x: 0, value: 52)],
        ),
      );
      final normal = _MockYourNormalService();
      when(() => normal.fetchDay(any())).thenThrow(Exception('no range'));

      final controller = await _load(
        service,
        TrendsMetric.hrv,
        TrendPeriod.day,
        normal: normal,
      );

      expect(controller.yourNormal.value, isNull);
      expect(controller.hrvBandLow, isNull);
      expect(controller.hrvBandHigh, isNull);
      expect(controller.hrvRangeText, '—');
      expect(controller.screenState, TrendsScreenState.hrvDay);
      expect(controller.status.value, LoadStatus.ready);
    });
  });

  group('RHR', () {
    test('the day state reports the baseline and the move', () async {
      final service = _MockTrendsService();
      when(() => service.rhrDay(any())).thenAnswer(
        (_) async => const MetricDaySummary(
          dayKey: _dayKey,
          value: 54,
          baseline: 56.2,
          delta: -2.2,
        ),
      );

      final controller = await _load(
        service,
        TrendsMetric.rhr,
        TrendPeriod.day,
      );

      expect(controller.screenState, TrendsScreenState.rhrDay);
      expect(controller.rhrValueText, '54');
      expect(controller.rhrBaselineText, '56.2');
      expect(controller.rhrDeltaText, '−2.2');
    });

    test('the W, M and 6M states report their averages', () async {
      final service = _MockTrendsService();
      _stubRhrRanges(service);

      final controller = await _load(
        service,
        TrendsMetric.rhr,
        TrendPeriod.week,
      );

      expect(controller.screenState, TrendsScreenState.rhrWeek);
      expect(controller.rhrRangeAverageText, '56.4');
      expect(controller.rhrRangeTodayText, '54');
      expect(controller.rhrRangeMinText, '52');
      expect(controller.rhrRangeMaxText, '61');
      expect(controller.rhrRangeDaysText, '7');

      await controller.selectPeriod(TrendPeriod.month);
      expect(controller.screenState, TrendsScreenState.rhrMonth);
      expect(controller.rhrRangeAverageText, '56.2');

      await controller.selectPeriod(TrendPeriod.sixMonths);
      expect(controller.screenState, TrendsScreenState.rhrSixMonths);
      expect(controller.rhrRangeAverageText, '56.6');
    });
  });

  group('Heart rate', () {
    test('the day state reports the latest and the minute summary', () async {
      final service = _MockTrendsService();
      when(() => service.heartRateDay(any())).thenAnswer(
        (_) async => MetricDaySummary(
          dayKey: _dayKey,
          value: 68,
          average: 68,
          min: 54,
          max: 142,
          points: 1024,
          latestAt: DateTime.utc(2026, 11, 30, 9, 2),
          chart: const [TrendChartPoint(x: 550, value: 68)],
        ),
      );

      final controller = await _load(
        service,
        TrendsMetric.heartRate,
        TrendPeriod.day,
      );

      expect(controller.screenState, TrendsScreenState.heartRateDay);
      expect(controller.hrValueText, '68');
      expect(controller.hrLatestTimeText, '14:32');
      expect(controller.hrAverageText, '68');
      expect(controller.hrMinText, '54');
      expect(controller.hrMaxText, '142');
      expect(controller.hrPointsText, '1,024');
    });

    test('a range period is the Day-only state', () async {
      final service = _MockTrendsService();
      when(() => service.heartRateDay(any())).thenAnswer(
        (_) async => const MetricDaySummary(dayKey: _dayKey, value: 68),
      );

      final controller = await _load(
        service,
        TrendsMetric.heartRate,
        TrendPeriod.week,
      );

      expect(
        controller.screenState,
        TrendsScreenState.heartRateTrendUnavailable,
      );
      expect(controller.hrValueText, '68');
    });
  });

  group('SpO2', () {
    test('the day state reports the average and the spread', () async {
      final service = _MockTrendsService();
      when(() => service.spo2Day(any())).thenAnswer(
        (_) async => const MetricDaySummary(
          dayKey: _dayKey,
          value: 97,
          average: 96.95,
          min: 94,
          max: 99,
          points: 356,
          chart: [TrendChartPoint(x: 60, value: 97)],
        ),
      );

      final controller = await _load(
        service,
        TrendsMetric.spo2,
        TrendPeriod.day,
      );

      expect(controller.screenState, TrendsScreenState.spo2Day);
      expect(controller.spo2ValueText, '97');
      expect(controller.spo2AverageText, '97.0');
      expect(controller.spo2MinText, '94');
      expect(controller.spo2MaxText, '99');
      expect(controller.spo2PointsText, '356');
    });

    test('the W, M and 6M states report their averages', () async {
      final service = _MockTrendsService();
      _stubSpo2Ranges(service);

      final controller = await _load(
        service,
        TrendsMetric.spo2,
        TrendPeriod.week,
      );

      expect(controller.screenState, TrendsScreenState.spo2Week);
      expect(controller.spo2RangeAverageText, '96.6');
      expect(controller.spo2RangeTodayText, '97');
      expect(controller.spo2RangeMinText, '94');
      expect(controller.spo2RangeMaxText, '99');
      expect(controller.spo2RangeDaysText, '7');

      await controller.selectPeriod(TrendPeriod.month);
      expect(controller.screenState, TrendsScreenState.spo2Month);
      expect(controller.spo2RangeAverageText, '96.4');

      await controller.selectPeriod(TrendPeriod.sixMonths);
      expect(controller.screenState, TrendsScreenState.spo2SixMonths);
      expect(controller.spo2RangeAverageText, '96.2');
    });
  });

  group('Breath', () {
    test('the day state reports the respiratory rate', () async {
      final service = _MockTrendsService();
      when(() => service.breathDay(any())).thenAnswer(
        (_) async => const MetricDaySummary(
          dayKey: _dayKey,
          value: 14.2,
          average: 14.6,
          min: 12,
          max: 17,
          points: 356,
          chart: [TrendChartPoint(x: 60, value: 14.2)],
        ),
      );

      final controller = await _load(
        service,
        TrendsMetric.breath,
        TrendPeriod.day,
      );

      expect(controller.screenState, TrendsScreenState.breathDay);
      expect(controller.breathDayValueText, '14.2');
    });

    test('the W, M and 6M states are selected', () async {
      final service = _MockTrendsService();
      _stubBreathRanges(service);

      final controller = await _load(
        service,
        TrendsMetric.breath,
        TrendPeriod.week,
      );

      expect(controller.screenState, TrendsScreenState.breathWeek);

      await controller.selectPeriod(TrendPeriod.month);
      expect(controller.screenState, TrendsScreenState.breathMonth);

      await controller.selectPeriod(TrendPeriod.sixMonths);
      expect(controller.screenState, TrendsScreenState.breathSixMonths);
    });
  });

  group('HRV · SDNN', () {
    test('the HRV chip opens the measures row with RMSSD selected', () async {
      final service = _MockTrendsService();
      _stubHrvRanges(service);
      _stubSdnn(service);

      final controller = await _load(
        service,
        TrendsMetric.hrv,
        TrendPeriod.month,
      );
      await controller.toggleHrvMeasures();

      expect(controller.screenState, TrendsScreenState.sdnnRmssd);
      expect(controller.hrvMeasure.value, HrvMeasure.rmssd);
      expect(controller.rmssdTodayText, '52');
      expect(controller.rmssdAverageText, '47.0');
      expect(controller.rmssdDaysText, '30');
      expect(controller.rmssdMinText, '37');
      expect(controller.rmssdMaxText, '58');
    });

    test('SDNN selected reports the served summary and usual band', () async {
      final service = _MockTrendsService();
      _stubHrvRanges(service);
      _stubSdnn(service);

      final controller = await _load(
        service,
        TrendsMetric.hrv,
        TrendPeriod.month,
      );
      controller.measuresVisible.value = true;
      await controller.selectHrvMeasure(HrvMeasure.sdnn);

      expect(controller.screenState, TrendsScreenState.sdnnSelected);
      expect(controller.sdnnTodayText, '41');
      expect(controller.sdnnAvg30Text, '39.7');
      expect(controller.sdnnDays30Text, '30');
      expect(controller.sdnnUsualLow30Text, '32');
      expect(controller.sdnnUsualHigh30Text, '46');
    });

    test('a week keeps the SDNN summary on its 7-day fields', () async {
      final service = _MockTrendsService();
      _stubHrvRanges(service);
      _stubSdnn(service);

      final controller = await _load(
        service,
        TrendsMetric.hrv,
        TrendPeriod.week,
      );
      await controller.selectHrvMeasure(HrvMeasure.sdnn);

      expect(controller.screenState, TrendsScreenState.sdnnWeek);
      expect(controller.sdnnAvg7Text, '39.9');
      expect(controller.sdnnDays7Text, '7');
      expect(controller.sdnnUsualLow7Text, '32');
      expect(controller.sdnnUsualHigh7Text, '46');
    });

    test('a missing hrvSdnn is the no-data state', () async {
      final service = _MockTrendsService();
      _stubHrvRanges(service);
      when(
        () => service.sdnn(
          dayKey: any(named: 'dayKey'),
          period: any(named: 'period'),
        ),
      ).thenAnswer(
        (_) async => SdnnSummary(
          fromDayKey: '2026-11-01',
          toDayKey: _dayKey,
          rmssd: _rmssdRange(),
        ),
      );

      final controller = await _load(
        service,
        TrendsMetric.hrv,
        TrendPeriod.month,
      );
      controller.measuresVisible.value = true;
      await controller.selectHrvMeasure(HrvMeasure.sdnn);

      expect(controller.screenState, TrendsScreenState.sdnnNoData);
      expect(controller.sdnnTodayText, '—');
      expect(controller.sdnnAvg30Text, '—');
    });
  });
}

Future<TrendsController> _load(
  TrendsService service,
  TrendsMetric metric,
  TrendPeriod period, {
  YourNormalService? normal,
}) async {
  final controller = TrendsController(
    service,
    notes: _stubNotes(),
    dayKeys: fixedToday(_dayKey),
    normal: normal,
  );
  controller.metric.value = metric;
  controller.period.value = period;
  await controller.load();
  return controller;
}

void _stubHrvRanges(TrendsService service) {
  final mock = service as _MockTrendsService;
  when(
    () => mock.hrvTrend(
      dayKey: any(named: 'dayKey'),
      period: TrendPeriod.week,
    ),
  ).thenAnswer((_) async => _range(average: 47.4, min: 37, max: 55, days: 7, today: 52));
  when(
    () => mock.hrvTrend(
      dayKey: any(named: 'dayKey'),
      period: TrendPeriod.month,
    ),
  ).thenAnswer((_) async => _range(average: 47.0, min: 37, max: 58, days: 30, today: 52));
  when(
    () => mock.hrvTrend(
      dayKey: any(named: 'dayKey'),
      period: TrendPeriod.sixMonths,
    ),
  ).thenAnswer(
    (_) async => _range(average: 46.4, min: 35, max: 61, days: 180, today: 52),
  );
}

void _stubRhrRanges(TrendsService service) {
  final mock = service as _MockTrendsService;
  when(
    () => mock.rhrTrend(
      dayKey: any(named: 'dayKey'),
      period: TrendPeriod.week,
    ),
  ).thenAnswer((_) async => _range(average: 56.4, min: 52, max: 61, days: 7, today: 54));
  when(
    () => mock.rhrTrend(
      dayKey: any(named: 'dayKey'),
      period: TrendPeriod.month,
    ),
  ).thenAnswer((_) async => _range(average: 56.2, min: 52, max: 61, days: 30, today: 54));
  when(
    () => mock.rhrTrend(
      dayKey: any(named: 'dayKey'),
      period: TrendPeriod.sixMonths,
    ),
  ).thenAnswer(
    (_) async => _range(average: 56.6, min: 50, max: 62, days: 180, today: 54),
  );
}

void _stubSpo2Ranges(TrendsService service) {
  final mock = service as _MockTrendsService;
  when(
    () => mock.spo2Trend(
      dayKey: any(named: 'dayKey'),
      period: TrendPeriod.week,
    ),
  ).thenAnswer((_) async => _range(average: 96.6, min: 94, max: 99, days: 7, today: 97));
  when(
    () => mock.spo2Trend(
      dayKey: any(named: 'dayKey'),
      period: TrendPeriod.month,
    ),
  ).thenAnswer((_) async => _range(average: 96.4, min: 94, max: 99, days: 30, today: 97));
  when(
    () => mock.spo2Trend(
      dayKey: any(named: 'dayKey'),
      period: TrendPeriod.sixMonths,
    ),
  ).thenAnswer(
    (_) async => _range(average: 96.2, min: 93, max: 99, days: 180, today: 97),
  );
}

void _stubBreathRanges(TrendsService service) {
  final mock = service as _MockTrendsService;
  when(
    () => mock.breathTrend(
      dayKey: any(named: 'dayKey'),
      period: TrendPeriod.week,
    ),
  ).thenAnswer((_) async => _range(average: 14.6, min: 12, max: 17, days: 7, today: 14.2));
  when(
    () => mock.breathTrend(
      dayKey: any(named: 'dayKey'),
      period: TrendPeriod.month,
    ),
  ).thenAnswer((_) async => _range(average: 14.4, min: 12, max: 17, days: 30, today: 14.2));
  when(
    () => mock.breathTrend(
      dayKey: any(named: 'dayKey'),
      period: TrendPeriod.sixMonths,
    ),
  ).thenAnswer(
    (_) async => _range(average: 14.3, min: 11, max: 18, days: 180, today: 14.2),
  );
}

void _stubSdnn(TrendsService service) {
  final mock = service as _MockTrendsService;
  when(
    () => mock.sdnn(
      dayKey: any(named: 'dayKey'),
      period: any(named: 'period'),
    ),
  ).thenAnswer(
    (_) async => SdnnSummary(
      fromDayKey: '2026-11-01',
      toDayKey: _dayKey,
      rmssd: _rmssdRange(),
      summary: const HrvSdnn(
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
        for (var index = 0; index < 30; index++)
          TrendPoint(
            fromDayKey: _dayKey,
            toDayKey: _dayKey,
            value: 40 + (index % 3),
          ),
      ],
    ),
  );
}

MetricTrendSummary _rmssdRange() => _range(
  average: 47.0,
  min: 37,
  max: 58,
  days: 30,
  today: 52,
);

MetricTrendSummary _range({
  required double average,
  required double min,
  required double max,
  required int days,
  double? today,
}) => MetricTrendSummary(
  fromDayKey: '2026-11-01',
  toDayKey: _dayKey,
  today: today,
  average: average,
  min: min,
  max: max,
  daysWithData: days,
  points: [
    for (var index = 0; index < days; index++)
      TrendPoint(
        fromDayKey: _dayKey,
        toDayKey: _dayKey,
        value: min + (index % ((max - min).round() + 1)),
      ),
  ],
);
