// ignore_for_file: deprecated_member_use
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';

import '../../../../support/getx_test_helpers.dart';
import '../../../core/support/component_harness.dart';
import 'trends_recovery_fixtures.dart';

void main() {
  tearDown(resetGetx);

  testWidgets('Recovery Day shows the Pen hero, contributors and baseline', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.day);

    expect(find.text('Trends'), findsOneWidget);
    expect(find.text('30 days'), findsOneWidget);
    expect(find.text('Recovery'), findsOneWidget);
    expect(find.text('Sleep'), findsNWidgets(2));
    expect(find.text('Stress'), findsOneWidget);
    expect(find.text('Day'), findsOneWidget);
    expect(find.text('W'), findsOneWidget);
    expect(find.text('M'), findsOneWidget);
    expect(find.text('6M'), findsOneWidget);
    expect(find.text('Y'), findsOneWidget);

    expect(find.text('TODAY · MON 30 NOV'), findsOneWidget);
    expect(find.text('78'), findsOneWidget);
    expect(find.text('%'), findsOneWidget);
    expect(find.text('Push'), findsOneWidget);
    expect(find.text('you today'), findsOneWidget);

    expect(find.text('CONTRIBUTORS'), findsOneWidget);
    expect(find.text('HRV'), findsOneWidget);
    expect(find.text('52 ms'), findsOneWidget);
    expect(find.text('+8'), findsOneWidget);
    expect(find.text('Resting HR'), findsOneWidget);
    expect(find.text('54 bpm'), findsOneWidget);
    expect(find.text('−3'), findsOneWidget);
    expect(find.text('Breath'), findsOneWidget);
    expect(find.text('14.2 rpm'), findsOneWidget);
    expect(find.text('+0.2'), findsOneWidget);
    expect(find.text('86%'), findsOneWidget);
    expect(find.text('+4'), findsOneWidget);

    expect(find.text('30-DAY BASELINE'), findsOneWidget);
    expect(find.text('68 avg'), findsOneWidget);
    expect(find.text('78 today'), findsOneWidget);
    expect(find.text('Scored over 12 nights · no flags'), findsOneWidget);
  });

  testWidgets('Recovery W shows the average, chart and band counts', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.week);

    expect(find.text('AVERAGE · 7 DAYS'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('78'), findsOneWidget);
    expect(find.text('70'), findsOneWidget);
    expect(find.text('3 days off normal'), findsOneWidget);
    expect(find.text('NOV 24 – NOV 30'), findsOneWidget);
    expect(find.text('GOOD'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('FAIR'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('LOW'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
  });

  testWidgets('Recovery M shows the month average, chart and counts', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.month);

    expect(find.text('AVERAGE · 30 DAYS'), findsOneWidget);
    expect(find.text('78'), findsOneWidget);
    expect(find.text('68'), findsOneWidget);
    expect(find.text('15 good days'), findsOneWidget);
    expect(find.text('NOV 1 – NOV 30'), findsOneWidget);
    expect(find.text('15'), findsOneWidget);
    expect(find.text('14'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
  });

  testWidgets('Recovery 6M shows the six-month average and counts', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.sixMonths);

    expect(find.text('AVERAGE · 6 MONTHS'), findsOneWidget);
    expect(find.text('78'), findsOneWidget);
    expect(find.text('66'), findsOneWidget);
    expect(find.text('JUN 4 – NOV 30'), findsOneWidget);
    expect(find.text('96'), findsOneWidget);
    expect(find.text('72'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
    expect(find.text('a steady climb'), findsOneWidget);
  });

  testWidgets('Recovery Day renders in the dark theme', (tester) async {
    await _pump(tester, TrendPeriod.day, mode: TdMode.dark);

    expect(find.text('TODAY · MON 30 NOV'), findsOneWidget);
    expect(find.text('Push'), findsOneWidget);
    expect(find.text('Scored over 12 nights · no flags'), findsOneWidget);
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

  recoveryController(period);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: themed(mode, TdDayState.on, const TrendsView()),
    ),
  );
  await tester.pumpAndSettle();
}
