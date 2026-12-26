// ignore_for_file: deprecated_member_use

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/modules/trends/views/trends_view.dart';

import '../../../support/getx_test_helpers.dart';
import '../../../core/support/component_harness.dart';
import 'trends_recovery_fixtures.dart';
import 'trends_stress_fixtures.dart';
import '../../../support/fixed_today.dart';

void main() {
  tearDown(resetGetx);

  testWidgets('Stress Day shows the OpenPencil hero, gauge, chart and zone split', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.day);

    expect(find.text('Sleep'), findsOneWidget);
    expect(find.text('Stress'), findsOneWidget);
    expect(find.text('HRV'), findsOneWidget);
    expect(find.text('Recovery'), findsNothing);

    // 32 is the day's average; the time belongs to the latest reading's dot.
    expect(find.text('TODAY · AVERAGE'), findsOneWidget);
    expect(find.text('32'), findsOneWidget);
    expect(find.text('LOW'), findsNWidgets(2));
    expect(find.text('MEDIUM'), findsOneWidget);
    expect(find.text('HIGH'), findsOneWidget);
    expect(find.text('Latest'), findsOneWidget);
    expect(find.text('14:32'), findsOneWidget);
    expect(find.text('calm day'), findsOneWidget);

    expect(find.text('00:00 · sleep shaded'), findsOneWidget);
    expect(find.text('23:59'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);

    expect(find.text('DURING SLEEP'), findsOneWidget);
    expect(find.text('Average 12 · Low'), findsOneWidget);
    expect(find.text('Low 70% · Medium 25% · High 5%'), findsOneWidget);
    expect(find.text('WHOLE DAY'), findsOneWidget);
    expect(find.text('24h recorded'), findsOneWidget);
    expect(find.text('15h 40m'), findsOneWidget);
    expect(find.text('6h 30m'), findsOneWidget);
    expect(find.text('1h 50m'), findsOneWidget);
  });

  testWidgets('Stress W shows the average, chart and counts', (tester) async {
    await _pump(tester, TrendPeriod.week);

    expect(find.text('Sleep'), findsOneWidget);
    expect(find.text('Stress'), findsOneWidget);
    expect(find.text('HRV'), findsOneWidget);

    expect(find.text('AVERAGE · 7 DAYS'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('32'), findsOneWidget);
    expect(find.text('33.6'), findsOneWidget);
    expect(find.text('24 Nov'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);
    expect(find.text('LOW'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);
    expect(find.text('MEDIUM'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('HIGH'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('calm week'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
  });

  testWidgets('Stress M shows the month average and counts', (tester) async {
    await _pump(tester, TrendPeriod.month);

    expect(find.text('AVERAGE · 30 DAYS'), findsOneWidget);
    expect(find.text('32'), findsOneWidget);
    expect(find.text('33.5'), findsOneWidget);
    expect(find.text('1 Nov'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);
    expect(find.text('24'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('mostly low'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
  });

  testWidgets('Stress 6M shows the six-month average and counts', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.sixMonths);

    expect(find.text('AVERAGE · 6 MONTHS'), findsOneWidget);
    expect(find.text('32'), findsOneWidget);
    expect(find.text('35.2'), findsOneWidget);
    expect(find.text('Jun'), findsOneWidget);
    expect(find.text('Nov'), findsOneWidget);
    expect(find.text('150'), findsOneWidget);
    expect(find.text('28'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('calmer lately'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
  });

  testWidgets('Stress bars use the served medium and high cut-offs', (
    tester,
  ) async {
    final service = MockTrendsService();
    when(
      () => service.stressTrend(
        dayKey: any(named: 'dayKey'),
        period: TrendPeriod.week,
      ),
    ).thenAnswer(
      (_) async => StressTrendSummary(
        fromDayKey: '2026-11-24',
        toDayKey: recoveryDayKey,
        today: 80,
        average: 57.6,
        lowDays: 1,
        mediumDays: 2,
        highDays: 1,
        points: [
          for (final entry in const [
            (0, 39.0),
            (1, 40.0),
            (2, 80.0),
            (3, 50.0),
            (4, 20.0),
          ])
            TrendPoint(
              fromDayKey: shiftDayKey('2026-11-24', entry.$1),
              toDayKey: shiftDayKey('2026-11-24', entry.$1),
              value: entry.$2,
            ),
        ],
      ),
    );
    final controller = TrendsController(
      service,
      notes: notesService(),
      dayKeys: fixedToday(recoveryDayKey),
    );
    controller.metric.value = TrendsMetric.stress;
    controller.period.value = TrendPeriod.week;
    Get.put(controller);
    await controller.load();

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: themed(TdMode.light, TdDayState.on, const TrendsView()),
      ),
    );
    await tester.pumpAndSettle();

    final chart = tester.widget<BarChart>(find.byType(BarChart));
    final td = TdColors.of(TdMode.light, TdDayState.on);
    expect(chart.data.barGroups.map((group) => group.barRods.single.color), [
      td.dl,
      td.df,
      td.ink,
      td.df,
      td.dl,
    ]);
  });

  testWidgets('Stress Day renders in the dark theme', (tester) async {
    await _pump(tester, TrendPeriod.day, mode: TdMode.dark);

    expect(find.text('32'), findsOneWidget);
    expect(find.text('LOW'), findsNWidgets(2));
    expect(find.text('calm day'), findsOneWidget);
    expect(find.text('DURING SLEEP'), findsOneWidget);
  });
}

Future<void> _pump(
  WidgetTester tester,
  TrendPeriod period, {
  TdMode mode = TdMode.light,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 900);
  addTearDown(tester.view.reset);

  stressController(period: period);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: themed(mode, TdDayState.on, const TrendsView()),
    ),
  );
  await tester.pumpAndSettle();
}
