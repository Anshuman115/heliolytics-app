import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/models/your_normal.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/your_normal_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<YourNormalController> _load(YourNormalFixture fixture) async {
  final controller = fixture.put();
  await controller.load();
  return controller;
}

YourNormal _oneSignal({double? today, double? low = 38, double? high = 58}) =>
    YourNormal(
      dayKey: healthDayKey,
      baseline: const YourNormalBaseline(nights: 14, of: 14),
      signals: [
        YourNormalSignal(id: 'hrv', today: today, low: low, high: high),
      ],
    );

YourNormal _withBaseline(int nights, int of) => YourNormal(
  dayKey: healthDayKey,
  baseline: YourNormalBaseline(nights: nights, of: of),
  signals: const [
    YourNormalSignal(
      id: 'hrv',
      today: 52,
      low: 38,
      high: 58,
      nightsCounted: 9,
      partialNights: 1,
    ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(resetGetx);

  test('the ranges state counts the signals inside their bands', () async {
    final controller = await _load(YourNormalFixture.ranges());

    expect(controller.pageState, YourNormalPageState.ranges);
    expect(controller.status.value, LoadStatus.ready);
    expect(controller.signalCount, 4);
    expect(controller.inRangeCount, 4);
    expect(controller.allNormal, isTrue);
    expect(controller.baselineNights, 14);
    expect(controller.baselineOf, 14);
    expect(controller.isBuilding, isFalse);
    expect(controller.savedCopyClock, isNull);
  });

  test(
    'the shared grid counts the weakest signal and any partial night',
    () async {
      final controller = await _load(YourNormalFixture.ranges());

      expect(controller.countedNights, 28);
      expect(controller.partialNights, 2);
    },
  );

  test('a value on either band edge is in range', () async {
    final controller = await _load(YourNormalFixture.ranges());

    controller.data.value = _oneSignal(today: 38);
    expect(controller.signalInRange(controller.signals.single), isTrue);
    expect(controller.allNormal, isTrue);

    controller.data.value = _oneSignal(today: 58);
    expect(controller.signalInRange(controller.signals.single), isTrue);

    controller.data.value = _oneSignal(today: 37.9);
    expect(controller.signalInRange(controller.signals.single), isFalse);
    expect(controller.inRangeCount, 0);
    expect(controller.allNormal, isFalse);

    controller.data.value = _oneSignal(today: 58.1);
    expect(controller.signalInRange(controller.signals.single), isFalse);

    controller.data.value = _oneSignal(today: null);
    expect(controller.signalInRange(controller.signals.single), isFalse);
  });

  test('one signal outside its band clears all normal', () async {
    final controller = await _load(YourNormalFixture.ranges());

    controller.data.value = const YourNormal(
      dayKey: healthDayKey,
      baseline: YourNormalBaseline(nights: 14, of: 14),
      signals: [
        YourNormalSignal(id: 'hrv', today: 52, low: 38, high: 58),
        YourNormalSignal(id: 'rhr', today: 70, low: 51, high: 58),
      ],
    );

    expect(controller.inRangeCount, 1);
    expect(controller.signalCount, 2);
    expect(controller.allNormal, isFalse);
  });

  test('a baseline under its target draws the learning state', () async {
    final controller = await _load(YourNormalFixture.buildingBaseline());

    expect(controller.pageState, YourNormalPageState.buildingBaseline);
    expect(controller.baselineNights, 9);
    expect(controller.baselineOf, 14);
    expect(controller.isBuilding, isTrue);

    controller.data.value = _withBaseline(13, 14);
    expect(controller.pageState, YourNormalPageState.buildingBaseline);

    controller.data.value = _withBaseline(14, 14);
    expect(controller.pageState, YourNormalPageState.ranges);
  });

  test(
    'one opened signal draws its month chart and the band figures',
    () async {
      final fixture = YourNormalFixture.ranges();
      final controller = await _load(fixture);

      await controller.expand('hrv');

      expect(controller.pageState, YourNormalPageState.rangeExpanded);
      expect(controller.expandedId.value, 'hrv');
      expect(controller.expandedSignal?.id, 'hrv');
      expect(controller.expandedLow, 38);
      expect(controller.expandedMiddle, 48);
      expect(controller.expandedHigh, 58);
      expect(controller.expandedPreviousLow, 41);
      expect(controller.expandedPreviousHigh, 60);
      expect(controller.trendStatus.value, LoadStatus.ready);
      expect(controller.chartValues, hasLength(30));
      expect(controller.chartHasValues, isTrue);
      expect(controller.chartFromDayKey, '2026-11-01');
      expect(controller.chartToDayKey, healthDayKey);
      verify(
        () => fixture.trends.hrvTrend(
          dayKey: healthDayKey,
          period: TrendPeriod.month,
        ),
      ).called(1);
    },
  );

  test('opening another signal replaces the chart', () async {
    final fixture = YourNormalFixture.ranges();
    final controller = await _load(fixture);

    await controller.expand('temp');

    expect(controller.expandedId.value, 'temp');
    expect(controller.expandedLow, -0.3);
    expect(controller.expandedMiddle, closeTo(0, 0.0001));
    verify(
      () => fixture.trends.tempTrend(
        dayKey: healthDayKey,
        period: TrendPeriod.month,
      ),
    ).called(1);
    verifyNever(
      () => fixture.trends.hrvTrend(
        dayKey: healthDayKey,
        period: TrendPeriod.month,
      ),
    );
  });

  test('collapsing returns to the ranges', () async {
    final controller = await _load(YourNormalFixture.ranges());
    await controller.expand('hrv');

    controller.collapse();

    expect(controller.pageState, YourNormalPageState.ranges);
    expect(controller.expandedId.value, isNull);
    expect(controller.expandedSignal, isNull);
    expect(controller.trend.value, isNull);
  });

  test('tapping the open signal again collapses it', () async {
    final controller = await _load(YourNormalFixture.ranges());

    await controller.toggle('hrv');
    expect(controller.pageState, YourNormalPageState.rangeExpanded);

    await controller.toggle('hrv');
    expect(controller.pageState, YourNormalPageState.ranges);
  });

  test('a signal the payload does not carry does not open', () async {
    final fixture = YourNormalFixture.ranges();
    final controller = await _load(fixture);

    await controller.expand('spo2');

    expect(controller.expandedId.value, isNull);
    expect(controller.pageState, YourNormalPageState.ranges);
    verifyNever(
      () => fixture.trends.hrvTrend(
        dayKey: healthDayKey,
        period: TrendPeriod.month,
      ),
    );
  });

  test('a failed chart read keeps the card failed and retries', () async {
    final fixture = YourNormalFixture.trendFails();
    final controller = await _load(fixture);

    await controller.expand('hrv');

    expect(controller.pageState, YourNormalPageState.rangeExpanded);
    expect(controller.expandedLow, 38);
    expect(controller.trendStatus.value, LoadStatus.failed);

    when(
      () => fixture.trends.hrvTrend(
        dayKey: any(named: 'dayKey'),
        period: TrendPeriod.month,
      ),
    ).thenAnswer((_) async => monthTrend());
    await controller.retryTrend();

    expect(controller.trendStatus.value, LoadStatus.ready);
    expect(controller.chartValues, hasLength(30));
  });

  test('a failed request draws the notice', () async {
    final controller = await _load(YourNormalFixture.failed());

    expect(controller.pageState, YourNormalPageState.failed);
    expect(controller.status.value, LoadStatus.failed);
  });

  test('a pending request keeps the loading state', () async {
    final controller = YourNormalFixture.loading().put();
    await Future<void>.delayed(Duration.zero);

    expect(controller.pageState, YourNormalPageState.loading);
  });

  test('a saved copy draws the offline state with its time', () async {
    final controller = await _load(YourNormalFixture.offline());

    expect(controller.pageState, YourNormalPageState.offline);
    expect(controller.inRangeCount, 4);
    expect(controller.savedCopyClock, '09:40');
  });

  test('moving the day reads the day and closes the chart', () async {
    final controller = await _load(YourNormalFixture.ranges());
    await controller.expand('hrv');

    await controller.setDay('2026-11-29');

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.expandedId.value, isNull);
    expect(controller.trend.value, isNull);
    expect(controller.pageState, YourNormalPageState.ranges);
  });

  test('a late reply for an old day never replaces the new day', () async {
    final fixture = YourNormalFixture.ranges();
    final old = Completer<YourNormal>();
    final fresh = Completer<YourNormal>();
    when(
      () => fixture.normal.fetchDay('2026-11-30'),
    ).thenAnswer((_) => old.future);
    when(
      () => fixture.normal.fetchDay('2026-11-29'),
    ).thenAnswer((_) => fresh.future);
    final controller = YourNormalController(
      dayKey: '2026-11-30',
      normal: fixture.normal,
      trends: fixture.trends,
      connectivity: fixture.connectivity,
    );

    final staleLoad = controller.load();
    final newLoad = controller.setDay('2026-11-29');
    fresh.complete(_withBaseline(14, 14));
    await newLoad;
    old.complete(_withBaseline(9, 14));
    await staleLoad;

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.baselineNights, 14);
    expect(controller.status.value, LoadStatus.ready);
  });

  test('a late chart for a signal no longer open never replaces it', () async {
    final fixture = YourNormalFixture.ranges();
    final hrv = Completer<MetricTrendSummary>();
    final rhr = Completer<MetricTrendSummary>();
    when(
      () => fixture.normal.fetchDay(any()),
    ).thenAnswer((_) async => fixture.data!);
    when(
      () => fixture.trends.hrvTrend(
        dayKey: any(named: 'dayKey'),
        period: TrendPeriod.month,
      ),
    ).thenAnswer((_) => hrv.future);
    when(
      () => fixture.trends.rhrTrend(
        dayKey: any(named: 'dayKey'),
        period: TrendPeriod.month,
      ),
    ).thenAnswer((_) => rhr.future);
    final controller = YourNormalController(
      dayKey: healthDayKey,
      normal: fixture.normal,
      trends: fixture.trends,
      connectivity: fixture.connectivity,
    );
    await controller.load();

    final hrvLoad = controller.expand('hrv');
    final rhrLoad = controller.expand('rhr');
    rhr.complete(monthTrend(from: '2026-11-02'));
    await rhrLoad;
    expect(controller.expandedId.value, 'rhr');
    expect(controller.chartFromDayKey, '2026-11-02');

    hrv.complete(monthTrend(from: '2026-10-01'));
    await hrvLoad;

    expect(controller.expandedId.value, 'rhr');
    expect(controller.chartFromDayKey, '2026-11-02');
    expect(controller.trendStatus.value, LoadStatus.ready);
  });

  test('HRV to RHR to HRV keeps the newest HRV chart when an old failure lands last', () async {
    final fixture = YourNormalFixture.ranges();
    final firstHrv = Completer<MetricTrendSummary>();
    final rhrReply = Completer<MetricTrendSummary>();
    final lastHrv = Completer<MetricTrendSummary>();
    var hrvCalls = 0;
    when(
      () => fixture.normal.fetchDay(any()),
    ).thenAnswer((_) async => fixture.data!);
    when(
      () => fixture.trends.hrvTrend(
        dayKey: any(named: 'dayKey'),
        period: TrendPeriod.month,
      ),
    ).thenAnswer((_) {
      hrvCalls++;
      return hrvCalls == 1 ? firstHrv.future : lastHrv.future;
    });
    when(
      () => fixture.trends.rhrTrend(
        dayKey: any(named: 'dayKey'),
        period: TrendPeriod.month,
      ),
    ).thenAnswer((_) => rhrReply.future);
    final controller = YourNormalController(
      dayKey: healthDayKey,
      normal: fixture.normal,
      trends: fixture.trends,
      connectivity: fixture.connectivity,
    );
    await controller.load();

    final firstLoad = controller.expand('hrv');
    final rhrLoad = controller.expand('rhr');
    rhrReply.complete(monthTrend(from: '2026-11-02'));
    await rhrLoad;
    expect(controller.expandedId.value, 'rhr');

    final lastLoad = controller.expand('hrv');
    lastHrv.complete(monthTrend(from: '2026-11-03'));
    await lastLoad;
    expect(controller.chartFromDayKey, '2026-11-03');
    expect(controller.trendStatus.value, LoadStatus.ready);

    firstHrv.completeError(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/daily-metrics',
      ),
    );
    await firstLoad;

    expect(controller.expandedId.value, 'hrv');
    expect(controller.chartFromDayKey, '2026-11-03');
    expect(controller.trendStatus.value, LoadStatus.ready);
  });

  test('repeated opening of the same signal keeps the newest chart', () async {
    final fixture = YourNormalFixture.ranges();
    final first = Completer<MetricTrendSummary>();
    final second = Completer<MetricTrendSummary>();
    var calls = 0;
    when(
      () => fixture.normal.fetchDay(any()),
    ).thenAnswer((_) async => fixture.data!);
    when(
      () => fixture.trends.hrvTrend(
        dayKey: any(named: 'dayKey'),
        period: TrendPeriod.month,
      ),
    ).thenAnswer((_) {
      calls++;
      return calls == 1 ? first.future : second.future;
    });
    final controller = YourNormalController(
      dayKey: healthDayKey,
      normal: fixture.normal,
      trends: fixture.trends,
      connectivity: fixture.connectivity,
    );
    await controller.load();

    final firstLoad = controller.expand('hrv');
    final secondLoad = controller.expand('hrv');
    second.complete(monthTrend(from: '2026-11-05'));
    await secondLoad;
    expect(controller.chartFromDayKey, '2026-11-05');

    first.complete(monthTrend(from: '2026-10-01'));
    await firstLoad;

    expect(controller.expandedId.value, 'hrv');
    expect(controller.chartFromDayKey, '2026-11-05');
    expect(controller.trendStatus.value, LoadStatus.ready);
  });

  test('closing the chart drops its late reply', () async {
    final fixture = YourNormalFixture.ranges();
    final reply = Completer<MetricTrendSummary>();
    when(
      () => fixture.normal.fetchDay(any()),
    ).thenAnswer((_) async => fixture.data!);
    when(
      () => fixture.trends.hrvTrend(
        dayKey: any(named: 'dayKey'),
        period: TrendPeriod.month,
      ),
    ).thenAnswer((_) => reply.future);
    final controller = YourNormalController(
      dayKey: healthDayKey,
      normal: fixture.normal,
      trends: fixture.trends,
      connectivity: fixture.connectivity,
    );
    await controller.load();

    final load = controller.expand('hrv');
    controller.collapse();
    reply.complete(monthTrend());
    await load;

    expect(controller.expandedId.value, isNull);
    expect(controller.trend.value, isNull);
    expect(controller.trendStatus.value, LoadStatus.loading);
  });
}
