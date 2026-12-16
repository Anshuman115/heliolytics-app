import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/models/your_normal.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import '../../../../support/fixed_today.dart';

const _dayKey = '2026-11-30';
const _rangeFrom = '2026-11-01';

class _MockTrendsService extends Mock implements TrendsService {}

class _MockNotesService extends Mock implements NotesService {}

class _MockYourNormalService extends Mock implements YourNormalService {}

NotesService _stubNotes() {
  final notes = _MockNotesService();
  when(
    () => notes.fetchDay(any()),
  ).thenAnswer((_) async => const DayNotes(dayKey: _dayKey));
  return notes;
}

TrendsController _controller(
  TrendsService service, {
  YourNormalService? normal,
  String? initialMetric,
  NotesService? notes,
}) => TrendsController(
  service,
  notes: notes ?? _stubNotes(),
  dayKeys: fixedToday(_dayKey),
  initialMetric: initialMetric,
  normal: normal,
);

Future<TrendsController> _loadHrvDay(
  TrendsService service, {
  MetricDaySummary? day,
  YourNormalService? normal,
}) async {
  when(() => service.hrvDay(any())).thenAnswer(
    (_) async => day ?? const MetricDaySummary(dayKey: _dayKey, value: 52),
  );
  final controller = _controller(service, normal: normal);
  controller.metric.value = TrendsMetric.hrv;
  await controller.load();
  return controller;
}

Future<TrendsController> _loadHrvMonth(
  TrendsService service, {
  MetricTrendSummary? trend,
}) async {
  when(
    () => service.hrvTrend(
      dayKey: any(named: 'dayKey'),
      period: any(named: 'period'),
    ),
  ).thenAnswer((_) async => trend ?? _trend(days: 30));
  when(
    () => service.sdnn(
      dayKey: any(named: 'dayKey'),
      period: any(named: 'period'),
    ),
  ).thenAnswer(
    (_) async => SdnnSummary(
      fromDayKey: _rangeFrom,
      toDayKey: _dayKey,
      rmssd: _trend(days: 30),
    ),
  );
  final controller = _controller(service);
  controller.metric.value = TrendsMetric.hrv;
  controller.period.value = TrendPeriod.month;
  await controller.load();
  return controller;
}

Future<TrendsController> _loadRhrDay(
  TrendsService service,
  YourNormalService normal, {
  double? value,
}) async {
  when(
    () => service.rhrDay(any()),
  ).thenAnswer((_) async => MetricDaySummary(dayKey: _dayKey, value: value));
  when(
    () => normal.fetchDay(any()),
  ).thenAnswer((_) async => _yourNormal(rhrLow: 56, rhrHigh: 60));
  final controller = _controller(service, normal: normal);
  controller.metric.value = TrendsMetric.rhr;
  await controller.load();
  return controller;
}

MetricTrendSummary _trend({required int days}) => MetricTrendSummary(
  fromDayKey: _rangeFrom,
  toDayKey: _dayKey,
  today: 52,
  average: days == 0 ? null : 47,
  min: 37,
  max: 58,
  daysWithData: days,
  points: [
    for (var index = 0; index < days; index++)
      const TrendPoint(fromDayKey: _dayKey, toDayKey: _dayKey, value: 47),
  ],
);

YourNormal _yourNormal({
  double hrvLow = 38,
  double hrvHigh = 48,
  double rhrLow = 52,
  double rhrHigh = 60,
}) => YourNormal(
  dayKey: _dayKey,
  baseline: const YourNormalBaseline(nights: 9, of: 14),
  signals: [
    YourNormalSignal(id: 'hrv', today: 52, low: hrvLow, high: hrvHigh),
    YourNormalSignal(id: 'rhr', today: 54, low: rhrLow, high: rhrHigh),
  ],
);

YourNormalService _normalWith(YourNormal value) {
  final normal = _MockYourNormalService();
  when(() => normal.fetchDay(any())).thenAnswer((_) async => value);
  return normal;
}

void main() {
  setUpAll(() => registerFallbackValue(TrendPeriod.day));

  group('Trends shared states', () {
    test('an unknown route name wins over every other state', () {
      final controller = _controller(
        _MockTrendsService(),
        initialMetric: 'skin_temp_v2',
      );
      controller.onInit();

      expect(controller.unknownMetric.value, isTrue);
      expect(controller.screenState, TrendsScreenState.unknownMetric);
    });

    test('a pending page request reports the loading state', () async {
      final service = _MockTrendsService();
      final pending = Completer<RecoveryDaySummary>();
      when(() => service.recoveryDay(any())).thenAnswer((_) => pending.future);

      final controller = _controller(service);
      final load = controller.load();

      expect(controller.status.value, LoadStatus.loading);
      expect(controller.screenState, TrendsScreenState.loading);

      pending.complete(
        const RecoveryDaySummary(dayKey: _dayKey, readiness: 78),
      );
      await load;

      expect(controller.screenState, TrendsScreenState.recoveryDay);
    });

    test('a failed page request reports the error state', () async {
      final service = _MockTrendsService();
      when(() => service.recoveryDay(any())).thenThrow(StateError('boom'));

      final controller = _controller(service);
      await controller.load();

      expect(controller.status.value, LoadStatus.failed);
      expect(controller.screenState, TrendsScreenState.failed);
    });

    test('a day without a daily row is no day data', () async {
      final controller = await _loadHrvDay(
        _MockTrendsService(),
        day: const MetricDaySummary(dayKey: _dayKey, hasDay: false),
      );

      expect(controller.screenState, TrendsScreenState.noDayData);
    });

    test('a stored day with no metric value is no reading', () async {
      final controller = await _loadHrvDay(
        _MockTrendsService(),
        day: const MetricDaySummary(dayKey: _dayKey),
      );

      expect(controller.screenState, TrendsScreenState.dayNoReading);
    });

    test('a summary without minute samples is summary only', () async {
      final controller = await _loadHrvDay(
        _MockTrendsService(),
        day: const MetricDaySummary(dayKey: _dayKey, value: 52, points: 0),
      );

      expect(controller.screenState, TrendsScreenState.daySummaryOnly);
    });

    test('a failed minute series with a summary is the series error', () async {
      final controller = await _loadHrvDay(
        _MockTrendsService(),
        day: const MetricDaySummary(
          dayKey: _dayKey,
          value: 52,
          points: 0,
          seriesFailed: true,
        ),
      );

      expect(controller.screenState, TrendsScreenState.seriesError);
    });

    test(
      'an open info sheet on a loaded HRV day is the info sheet state',
      () async {
        final controller = await _loadHrvDay(_MockTrendsService());

        controller.showInfoSheet();

        expect(controller.screenState, TrendsScreenState.hrvInfoSheet);
      },
    );

    test('a pending trend request reports the trend loading state', () async {
      final service = _MockTrendsService();
      final pending = Completer<MetricTrendSummary>();
      when(
        () => service.hrvTrend(
          dayKey: any(named: 'dayKey'),
          period: any(named: 'period'),
        ),
      ).thenAnswer((_) => pending.future);
      when(
        () => service.sdnn(
          dayKey: any(named: 'dayKey'),
          period: any(named: 'period'),
        ),
      ).thenAnswer(
        (_) async => SdnnSummary(
          fromDayKey: _rangeFrom,
          toDayKey: _dayKey,
          rmssd: _trend(days: 30),
        ),
      );

      final controller = _controller(service);
      controller.metric.value = TrendsMetric.hrv;
      controller.period.value = TrendPeriod.month;
      final load = controller.load();

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.trendStatus.value, LoadStatus.loading);
      expect(controller.screenState, TrendsScreenState.trendLoading);

      pending.complete(_trend(days: 30));
      await load;

      expect(controller.screenState, TrendsScreenState.hrvMonth);
    });

    test(
      'a failed trend keeps the page ready and reports the trend error',
      () async {
        final service = _MockTrendsService();
        when(
          () => service.hrvTrend(
            dayKey: any(named: 'dayKey'),
            period: any(named: 'period'),
          ),
        ).thenThrow(StateError('boom'));

        final controller = _controller(service);
        controller.metric.value = TrendsMetric.hrv;
        controller.period.value = TrendPeriod.month;
        await controller.load();

        expect(controller.status.value, LoadStatus.ready);
        expect(controller.trendStatus.value, LoadStatus.failed);
        expect(controller.screenState, TrendsScreenState.trendError);
      },
    );

    test('a trend without points reports the trend empty state', () async {
      final controller = await _loadHrvMonth(
        _MockTrendsService(),
        trend: _trend(days: 0),
      );

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.trendStatus.value, LoadStatus.ready);
      expect(controller.screenState, TrendsScreenState.trendEmpty);
    });

    test('a notes failure leaves the page loaded with no note', () async {
      final notes = _MockNotesService();
      when(() => notes.fetchDay(any())).thenThrow(StateError('boom'));
      final service = _MockTrendsService();
      when(() => service.hrvDay(any())).thenAnswer(
        (_) async => const MetricDaySummary(dayKey: _dayKey, value: 52),
      );

      final controller = _controller(service, notes: notes);
      controller.metric.value = TrendsMetric.hrv;
      await controller.load();

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.noteFor('trends-hrv'), isNull);
    });
  });

  group('Trends shared pill', () {
    test('HRV above the usual band is good', () async {
      final controller = await _loadHrvDay(
        _MockTrendsService(),
        day: const MetricDaySummary(dayKey: _dayKey, value: 52),
        normal: _normalWith(_yourNormal(hrvLow: 38, hrvHigh: 48)),
      );

      expect(controller.metricPill, MetricPill.good);
    });

    test('HRV inside the usual band is normal', () async {
      final controller = await _loadHrvDay(
        _MockTrendsService(),
        day: const MetricDaySummary(dayKey: _dayKey, value: 45),
        normal: _normalWith(_yourNormal(hrvLow: 38, hrvHigh: 48)),
      );

      expect(controller.metricPill, MetricPill.normal);
    });

    test('HRV below the usual band is low', () async {
      final controller = await _loadHrvDay(
        _MockTrendsService(),
        day: const MetricDaySummary(dayKey: _dayKey, value: 30),
        normal: _normalWith(_yourNormal(hrvLow: 38, hrvHigh: 48)),
      );

      expect(controller.metricPill, MetricPill.low);
    });

    test('HRV without a served band has no pill', () async {
      final controller = await _loadHrvDay(
        _MockTrendsService(),
        day: const MetricDaySummary(dayKey: _dayKey, value: 52),
      );

      expect(controller.metricPill, isNull);
    });

    test('resting HR below the usual band is good', () async {
      final controller = await _loadRhrDay(
        _MockTrendsService(),
        _normalWith(_yourNormal()),
        value: 54,
      );

      expect(controller.metricPill, MetricPill.good);
    });

    test('resting HR above the usual band is high', () async {
      final controller = await _loadRhrDay(
        _MockTrendsService(),
        _normalWith(_yourNormal()),
        value: 62,
      );

      expect(controller.metricPill, MetricPill.high);
    });

    test('resting HR inside the usual band is normal', () async {
      final controller = await _loadRhrDay(
        _MockTrendsService(),
        _normalWith(_yourNormal()),
        value: 58,
      );

      expect(controller.metricPill, MetricPill.normal);
    });
  });
}
