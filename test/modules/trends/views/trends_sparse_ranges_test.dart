// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/modules/trends/views/trend_metric_parts.dart';
import 'package:heliolytics/modules/trends/views/trends_view.dart';
import 'package:mocktail/mocktail.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/fixed_today.dart';
import '../../../support/getx_test_helpers.dart';
import '../../../support/large_text.dart';
import '../../../support/readable_text.dart';
import 'trends_metric_fixtures.dart';
import 'trends_recovery_fixtures.dart';
import 'trends_shared_fixtures.dart';
import 'trends_sleep_fixtures.dart';
import 'trends_stress_fixtures.dart';

void main() {
  setUpAll(() async {
    await loadOpenPencilFonts();
    registerFallbackValue(TrendPeriod.day);
  });
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    final td = TdColors.of(mode, TdDayState.on);

    testWidgets('${mode.name}: a month missing its last 14 days stays blank there', (
      tester,
    ) async {
      final controller = await metricController(
        metric: TrendsMetric.hrv,
        period: TrendPeriod.month,
      );
      controller.hrvTrend.value = _range([
        for (var day = 0; day < 30; day++) day < 16 ? 45.0 + day % 3 : null,
      ], today: null);
      await _show(tester, mode: mode);

      final data = tester.widget<LineChart>(find.byType(LineChart)).data;
      expect((data.minX, data.maxX), (0, 29));
      expect(data.lineBarsData.single.spots.last.x, 15);
      expect(data.lineBarsData.single.color, td.ink);
      // Today has no reading, and the last one is not passed off as today's.
      expect(_latestChip('—'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('14 of 30 without a reading')),
        findsOneWidget,
      );
    });

    testWidgets('${mode.name}: a zero day is a stub and a missing one is empty', (
      tester,
    ) async {
      final controller = await metricController(
        metric: TrendsMetric.load,
        period: TrendPeriod.week,
      );
      controller.loadTrend.value = _range(
        const [8.0, null, 0.0, 12.0, 6.0, 9.0, null],
        today: null,
      );
      await _show(tester, mode: mode);

      final chart = tester.widget<BarChart>(find.byType(BarChart)).data;
      final height = tester.getSize(find.byType(BarChart)).height;
      final rods = [for (final group in chart.barGroups) group.barRods.single];
      expect(rods, hasLength(7));
      expect(rods[1].toY, 0);
      expect(rods[2].toY / chart.maxY * height, closeTo(4, 0.01));
      expect(rods[6].toY, 0);
      // Nothing was measured on the last day, so no drawn bar claims to be it.
      expect(
        rods.where((rod) => rod.toY > 0).map((rod) => rod.color),
        isNot(contains(td.ac)),
      );
      expect(_latestChip('—'), findsOneWidget);
      expect(find.text('Low 0.0 · High 12.0'), findsOneWidget);
    });
  }

  testWidgets('a single and a flat week draw inside the frame', (tester) async {
    final controller = await metricController(
      metric: TrendsMetric.hrv,
      period: TrendPeriod.week,
    );
    controller.hrvTrend.value = _range(const [
      null,
      null,
      null,
      48.0,
      null,
      null,
      null,
    ], today: null);
    await _show(tester);

    var data = tester.widget<LineChart>(find.byType(LineChart)).data;
    expect(data.lineBarsData.single.spots, const [FlSpot(3, 48)]);
    expect(data.lineBarsData.single.dotData.show, isTrue);
    // One value is one label, not the same low and high twice.
    expect(find.text('48 ms'), findsOneWidget);

    controller.hrvTrend.value = _range(List.filled(7, 48.0), today: 48);
    await tester.pumpAndSettle();
    data = tester.widget<LineChart>(find.byType(LineChart)).data;
    expect(data.minY, lessThan(48));
    expect(data.maxY, greaterThan(48));
    expect(find.text('48 ms'), findsOneWidget);
  });

  testWidgets('a past resting HR of 75 names its day and stays on the scale', (
    tester,
  ) async {
    final controller = await metricController(
      metric: TrendsMetric.rhr,
      period: TrendPeriod.day,
    );
    controller.dayKey.value = '2026-11-27';
    controller.rhrDay.value = const MetricDaySummary(
      dayKey: '2026-11-27',
      value: 75,
      baseline: 56,
      delta: 19,
    );
    await _show(tester);

    expect(find.text('Today 75'), findsNothing);
    expect(find.text('27 Nov 75'), findsOneWidget);
    // The 40 to 70 scale grows to hold the reading.
    expect(find.text('70'), findsNothing);
    expect(find.text('40'), findsOneWidget);
  });

  testWidgets('a load difference that rounds to zero has no sign or arrow', (
    tester,
  ) async {
    final controller = await metricController(
      metric: TrendsMetric.load,
      period: TrendPeriod.day,
    );
    for (final delta in const [0.0, 0.04, -0.04]) {
      controller.loadDay.value = LoadDaySummary(
        metric: MetricDaySummary(
          dayKey: metricDayKey,
          value: 12.4,
          average: 12.4,
          delta: delta,
        ),
      );
      await tester.pumpWidget(const SizedBox());
      await _show(tester);

      expect(find.text('0.0'), findsOneWidget, reason: '$delta');
      expect(find.text('steady this month'), findsOneWidget);
      expect(find.byIcon(TdIcons.arrowUp), findsNothing);
      expect(find.byIcon(TdIcons.trendingUp), findsNothing);
    }
  });

  testWidgets('the band is named with its own range, apart from the extremes', (
    tester,
  ) async {
    await metricController(
      metric: TrendsMetric.hrv,
      period: TrendPeriod.month,
    );
    await _show(tester);

    final band = find.textContaining(RegExp(r'^Usual \d+–\d+ ms$'));
    expect(band, findsOneWidget);
    expect(find.text('Usual'), findsNothing);
    expect(
      tester.getTopLeft(band).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(find.byType(LineChart)).dy),
    );
    expect(
      find.bySemanticsLabel(RegExp(r'Low \d+, high \d+ ms\..*Usual \d+–\d+ ms')),
      findsOneWidget,
    );
  });

  for (final (mode, day) in tdThemes) {
    testWidgets('${themeSuffix(mode, day)}: the latest chip is readable', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: themed(mode, day, const TrendLatestChip(value: '52')),
        ),
      );
      final surface = TdColors.of(mode, day).ink;
      for (final text in tester.widgetList<Text>(find.byType(Text))) {
        expect(
          contrastOf(text.style!.color!, surface),
          greaterThanOrEqualTo(4.5),
          reason: text.data,
        );
      }
    });
  }

  testWidgets('the loading page fits a 320 dp phone', (tester) async {
    sharedControllerSync(scenario: SharedScenario.pageLoading);
    await _show(tester, size: const Size(320, 900));
    expect(tester.takeException(), isNull);
  });

  testWidgets('no word breaks in an empty six months at 2.0 text', (
    tester,
  ) async {
    sharedControllerSync(
      scenario: SharedScenario.trendEmpty,
      period: TrendPeriod.sixMonths,
    );
    await pumpAtTextScale(tester, const TrendsView(), width: 320, scale: 2);
    expect(tester.takeException(), isNull);
    expect(brokenWords(), isEmpty);
  });

  testWidgets('locked ranges fit a 320 dp phone at 2.0 text', (tester) async {
    await metricController(
      metric: TrendsMetric.heartRate,
      period: TrendPeriod.week,
    );
    await pumpAtTextScale(tester, const TrendsView(), width: 320, scale: 2);
    expect(find.byIcon(TdIcons.lock), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('saved numbers are marked saved, not current', (tester) async {
    final controller = recoveryController(
      TrendPeriod.week,
      connectivity: ConnectivityState()
        ..markSavedCopy(DateTime.utc(2026, 11, 30, 3, 32)),
    );
    await controller.load();
    await _show(tester);

    expect(find.text('saved'), findsOneWidget);
    expect(find.text('7 days'), findsNothing);
    expect(find.byType(BarChart), findsOneWidget);
  });

  testWidgets('a small value stands above a zero, and a missing one is empty', (
    tester,
  ) async {
    Future<List<double>> heights({double? maxY}) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 300,
              height: 112,
              child: themed(
                TdMode.light,
                TdDayState.on,
                TrendBarChart(
                  values: const [0, 0.1, 2, 100, null],
                  colors: List.filled(5, TdColors.lightOn.ink),
                  gap: 2,
                  maxY: maxY,
                ),
              ),
            ),
          ),
        ),
      );
      final data = tester.widget<BarChart>(find.byType(BarChart)).data;
      return [
        for (final group in data.barGroups)
          group.barRods.single.toY / data.maxY * 112,
      ];
    }

    // The scaled range frames, then a fixed domain as the year frame has.
    for (final maxY in const [null, 100.0]) {
      final [zero, tiny, small, full, missing] = await heights(maxY: maxY);
      expect(missing, 0);
      expect(zero, closeTo(4, 0.01));
      expect(tiny, greaterThan(zero));
      expect(small, greaterThanOrEqualTo(tiny));
      expect(full, greaterThan(small));
    }
  });

  testWidgets('a late metric never shows under the next one', (tester) async {
    final load = Completer<MetricTrendSummary>();
    final service = MockTrendsService();
    when(
      () => service.caloriesTrend(
        dayKey: any(named: 'dayKey'),
        period: any(named: 'period'),
      ),
    ).thenAnswer((_) async => caloriesTrendFixture(TrendPeriod.week));
    when(
      () => service.loadTrend(
        dayKey: any(named: 'dayKey'),
        period: any(named: 'period'),
      ),
    ).thenAnswer((_) => load.future);
    final controller = TrendsController(
      service,
      notes: notesService(),
      dayKeys: fixedToday(metricDayKey),
    );
    controller.metric.value = TrendsMetric.calories;
    controller.period.value = TrendPeriod.week;
    Get.put(controller);
    await controller.load();
    await _show(tester);
    expect(find.text('442'), findsOneWidget);

    // The old metric's numbers leave while the new one is read.
    unawaited(controller.selectMetric(TrendsMetric.load));
    await tester.pump();
    expect(controller.metric.value, TrendsMetric.load);
    expect(find.text('442'), findsNothing);
    expect(find.byType(BarChart), findsNothing);

    // Back before the answer; the late load stays out.
    await controller.selectMetric(TrendsMetric.calories);
    load.complete(loadTrendFixture(TrendPeriod.week));
    await tester.pumpAndSettle();
    expect(find.text('442'), findsOneWidget);
    expect(find.text('10.6'), findsNothing);
    expect(controller.loadTrend.value, isNull);
  });

  testWidgets('old values leave with the old label while a period loads', (
    tester,
  ) async {
    final month = Completer<MetricTrendSummary>();
    final service = MockTrendsService();
    when(
      () => service.loadTrend(
        dayKey: any(named: 'dayKey'),
        period: any(named: 'period'),
      ),
    ).thenAnswer((call) {
      final period = call.namedArguments[#period] as TrendPeriod;
      return period == TrendPeriod.month
          ? month.future
          : Future.value(loadTrendFixture(period));
    });
    final controller = TrendsController(
      service,
      notes: notesService(),
      dayKeys: fixedToday(metricDayKey),
    );
    controller.metric.value = TrendsMetric.load;
    controller.period.value = TrendPeriod.week;
    Get.put(controller);
    await controller.load();
    await _show(tester);
    expect(find.text('10.6'), findsOneWidget);

    unawaited(controller.selectPeriod(TrendPeriod.month));
    await tester.pump();
    expect(find.text('30 days'), findsOneWidget);
    expect(find.text('10.6'), findsNothing);
    expect(find.byType(BarChart), findsNothing);

    // Back to the week before the month answers; the late month is dropped.
    await controller.selectPeriod(TrendPeriod.week);
    month.complete(loadTrendFixture(TrendPeriod.month));
    await tester.pumpAndSettle();
    expect(controller.period.value, TrendPeriod.week);
    expect(find.text('10.6'), findsOneWidget);
    expect(find.text('7 days'), findsOneWidget);
  });

  testWidgets('a load that fails leaves no value under the new label', (
    tester,
  ) async {
    final service = MockTrendsService();
    when(
      () => service.loadTrend(
        dayKey: any(named: 'dayKey'),
        period: any(named: 'period'),
      ),
    ).thenAnswer((call) async {
      final period = call.namedArguments[#period] as TrendPeriod;
      if (period == TrendPeriod.month) throw StateError('dropped');
      return loadTrendFixture(period);
    });
    final controller = TrendsController(
      service,
      notes: notesService(),
      dayKeys: fixedToday(metricDayKey),
    );
    controller.metric.value = TrendsMetric.load;
    controller.period.value = TrendPeriod.week;
    Get.put(controller);
    await controller.load();
    await _show(tester);

    await controller.selectPeriod(TrendPeriod.month);
    await tester.pumpAndSettle();
    expect(find.text('10.6'), findsNothing);
    expect(find.text('Trend unavailable'), findsOneWidget);
  });

  testWidgets('the Day axis spans the whole day and the ranges do not', (
    tester,
  ) async {
    await metricController(metric: TrendsMetric.spo2, period: TrendPeriod.day);
    await _show(tester);
    var data = tester.widget<LineChart>(find.byType(LineChart)).data;
    expect((data.minX, data.maxX), (0, trendDayLastMinute));

    resetGetx();
    await tester.pumpWidget(const SizedBox());
    await metricController(metric: TrendsMetric.spo2, period: TrendPeriod.week);
    await _show(tester);
    data = tester.widget<LineChart>(find.byType(LineChart)).data;
    expect((data.minX, data.maxX), (0, 6));
  });

  group('text at 1.6 on a 320 dp phone', () {
    const metrics = [
      TrendsMetric.hrv,
      TrendsMetric.rhr,
      TrendsMetric.spo2,
      TrendsMetric.breath,
      TrendsMetric.temp,
      TrendsMetric.sleepHrs,
      TrendsMetric.inBed,
      TrendsMetric.load,
      TrendsMetric.calories,
    ];
    const periods = [
      TrendPeriod.day,
      TrendPeriod.week,
      TrendPeriod.month,
      TrendPeriod.sixMonths,
    ];
    final scenes = <String, Future<void> Function()>{
      for (final period in periods) ...{
        for (final metric in metrics)
          '${metric.name} ${period.name}': () =>
              metricController(metric: metric, period: period),
        'recovery ${period.name}': () => recoveryController(period).load(),
        'sleep ${period.name}': () => sleepController(period: period).load(),
        'stress ${period.name}': () => stressController(period: period).load(),
      },
      for (final metric in const [
        TrendsMetric.heartRate,
        TrendsMetric.avgHr,
        TrendsMetric.efficiency,
      ])
        '${metric.name} day': () =>
            metricController(metric: metric, period: TrendPeriod.day),
      'recovery year': () => recoveryController(TrendPeriod.year).load(),
    };
    for (final MapEntry(key: name, value: open) in scenes.entries) {
      testWidgets('$name fits', (tester) async {
        await open();
        await _show(tester, size: const Size(320, 700), scale: 1.6);
        expect(tester.takeException(), isNull);
      });
    }
  });
}

Finder _latestChip(String value) =>
    find.widgetWithText(TrendLatestChip, value);

MetricTrendSummary _range(List<double?> values, {required double? today}) {
  final from = shiftDayKey(metricDayKey, 1 - values.length);
  final measured = values.nonNulls.toList();
  return MetricTrendSummary(
    fromDayKey: from,
    toDayKey: metricDayKey,
    today: today,
    average: measured.reduce((a, b) => a + b) / measured.length,
    daysWithData: measured.length,
    points: [
      for (final (index, value) in values.indexed)
        TrendPoint(
          fromDayKey: shiftDayKey(from, index),
          toDayKey: shiftDayKey(from, index),
          value: value,
        ),
    ],
    dailyValues: values,
  );
}

Future<void> _show(
  WidgetTester tester, {
  TdMode mode = TdMode.light,
  Size size = const Size(360, 900),
  double scale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: themed(mode, TdDayState.on, const TrendsView()),
    ),
  );
  await tester.pumpAndSettle();
}
