// ignore_for_file: deprecated_member_use

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';

import '../../../../support/getx_test_helpers.dart';
import '../../../core/support/component_harness.dart';
import 'trends_stress_fixtures.dart';

void main() {
  tearDown(resetGetx);

  testWidgets('Stress Day shows the Pen hero, gauge, chart and zone split', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.day);

    expect(find.text('Sleep'), findsOneWidget);
    expect(find.text('Stress'), findsOneWidget);
    expect(find.text('HRV'), findsOneWidget);
    expect(find.text('Recovery'), findsNothing);

    expect(find.text('TODAY · MON 30 NOV'), findsOneWidget);
    expect(find.text('32'), findsOneWidget);
    expect(find.text('LOW'), findsNWidgets(2));
    expect(find.text('MED'), findsOneWidget);
    expect(find.text('HIGH'), findsOneWidget);
    expect(find.text('latest 14:32'), findsOneWidget);
    expect(find.text('calm day'), findsOneWidget);

    expect(find.text('00:00 · sleep shaded'), findsOneWidget);
    expect(find.text('23:59'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);

    expect(find.text('DURING SLEEP'), findsOneWidget);
    expect(find.text('12 · low'), findsOneWidget);
    expect(find.text('Low 70 · Med 25 · High 5'), findsOneWidget);
    expect(find.text('WHOLE DAY'), findsOneWidget);
    expect(find.text('minutes per zone'), findsOneWidget);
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
    expect(find.text('NOV 24 – NOV 30'), findsOneWidget);
    expect(find.text('LOW'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);
    expect(find.text('MED'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('HIGH'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('calm week'), findsNothing);
    expect(find.byType(BarChart), findsOneWidget);
  });

  testWidgets('Stress M shows the month average and counts', (tester) async {
    await _pump(tester, TrendPeriod.month);

    expect(find.text('AVERAGE · 30 DAYS'), findsOneWidget);
    expect(find.text('32'), findsOneWidget);
    expect(find.text('33.5'), findsOneWidget);
    expect(find.text('NOV 1 – NOV 30'), findsOneWidget);
    expect(find.text('24'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('mostly low'), findsNothing);
    expect(find.byType(BarChart), findsOneWidget);
  });

  testWidgets('Stress 6M shows the six-month average and counts', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.sixMonths);

    expect(find.text('AVERAGE · 6 MONTHS'), findsOneWidget);
    expect(find.text('32'), findsOneWidget);
    expect(find.text('35.2'), findsOneWidget);
    expect(find.text('JUN 4 – NOV 30'), findsOneWidget);
    expect(find.text('150'), findsOneWidget);
    expect(find.text('28'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('calmer lately'), findsNothing);
    expect(find.byType(BarChart), findsOneWidget);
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
