// ignore_for_file: deprecated_member_use

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/trends/views/trends_view.dart';

import '../../../support/getx_test_helpers.dart';
import '../../../core/support/component_harness.dart';
import 'trends_sleep_fixtures.dart';

void main() {
  tearDown(resetGetx);

  testWidgets('Sleep Day shows the OpenPencil hero, timeline, stats and facts', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.day);

    expect(find.text('TODAY · MON 30 NOV'), findsOneWidget);
    expect(find.text('86'), findsOneWidget);
    // The sleep score is points, never a percentage.
    expect(find.text('%'), findsNothing);
    expect(find.text('7h 46m'), findsOneWidget);
    expect(find.text('95% efficient'), findsOneWidget);
    expect(find.text('woke 4 times'), findsOneWidget);

    expect(
      find.bySemanticsLabel(
        'Sleep cycle, 22:58 to 06:44. '
        'Light 3h 51m, REM 1h 52m, Deep 1h 38m, Awake 25m',
      ),
      findsOneWidget,
    );
    expect(find.text('SLEEP CYCLE'), findsOneWidget);
    expect(find.text('22:58'), findsOneWidget);
    expect(find.text('06:44'), findsOneWidget);

    expect(find.text('LIGHT'), findsOneWidget);
    expect(find.text('3h 51m'), findsOneWidget);
    expect(find.text('REM'), findsOneWidget);
    expect(find.text('1h 52m'), findsOneWidget);
    expect(find.text('DEEP'), findsOneWidget);
    expect(find.text('1h 38m'), findsOneWidget);
    expect(find.text('AWAKE'), findsOneWidget);
    expect(find.text('25m'), findsOneWidget);

    expect(find.text('In bed'), findsOneWidget);
    expect(find.text('8h 11m'), findsOneWidget);
    expect(find.text('Efficiency'), findsOneWidget);
    expect(find.text('95%'), findsOneWidget);
    expect(find.text('Woke'), findsOneWidget);
    expect(find.text('4 times'), findsOneWidget);
    expect(find.text('Naps'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('Sleep stress'), findsOneWidget);
    expect(find.text('8% · low'), findsOneWidget);

    expect(find.text('vs prior 30 days'), findsOneWidget);
    expect(find.text('+4m asleep'), findsOneWidget);
  });

  testWidgets('Sleep Stages partial shows the cut timeline and notes', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.day, partial: true);

    expect(find.text('TODAY · MON 30 NOV'), findsOneWidget);
    expect(find.text('86'), findsOneWidget);
    expect(find.text('7h 46m'), findsOneWidget);
    expect(find.text('partial stages'), findsOneWidget);
    expect(find.text('timeline cut short'), findsOneWidget);
    expect(find.text('SLEEP CYCLE'), findsOneWidget);
    expect(find.text('22:58'), findsOneWidget);
    expect(find.text('03:12'), findsOneWidget);
    expect(find.text('Strap sent part of the timeline.'), findsOneWidget);

    expect(find.text('LIGHT'), findsOneWidget);
    expect(find.text('3h 51m'), findsOneWidget);
    expect(find.text('REM'), findsOneWidget);
    expect(find.text('1h 52m'), findsOneWidget);
    expect(find.text('DEEP'), findsOneWidget);
    expect(find.text('1h 38m'), findsOneWidget);
    expect(find.text('AWAKE'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('Stage totals may be low.'), findsOneWidget);

    expect(find.text('In bed'), findsNothing);
    expect(find.text('vs prior 30 days'), findsNothing);
  });

  testWidgets('Sleep W shows the average, short-night note and stats', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.week);

    expect(find.text('AVERAGE · 7 DAYS'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('86'), findsOneWidget);
    expect(find.text('80'), findsOneWidget);
    expect(find.text('one short night'), findsOneWidget);
    expect(find.text('24 Nov'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);
    expect(find.text('ASLEEP'), findsOneWidget);
    expect(find.text('7h 52m'), findsOneWidget);
    expect(find.text('EFFICIENT'), findsOneWidget);
    expect(find.text('95%'), findsOneWidget);
    expect(find.text('SHORT'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
  });

  testWidgets('Sleep M shows the month average and stats', (tester) async {
    await _pump(tester, TrendPeriod.month);

    expect(find.text('AVERAGE · 30 DAYS'), findsOneWidget);
    expect(find.text('86'), findsOneWidget);
    expect(find.text('82'), findsOneWidget);
    expect(find.text('1 Nov'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);
    expect(find.text('7h 48m'), findsOneWidget);
    expect(find.text('94%'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('solid month'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
  });

  testWidgets('Sleep M draws the note above the chart, one gap apart', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.month);
    final note = find.text('solid month');
    expect(note, findsOneWidget);
    final noteBottom = tester.getBottomLeft(note).dy;
    final chartTop = tester.getTopLeft(find.byType(BarChart)).dy;

    // The gap to the card plus the card's own 18 px top padding.
    expect(chartTop - noteBottom, TdSize.sp10 + TdSize.sp18);
  });

  testWidgets('Sleep 6M shows the six-month average and stats', (tester) async {
    await _pump(tester, TrendPeriod.sixMonths);

    expect(find.text('AVERAGE · 6 MONTHS'), findsOneWidget);
    expect(find.text('86'), findsOneWidget);
    expect(find.text('81'), findsOneWidget);
    expect(find.text('Jun'), findsOneWidget);
    expect(find.text('Nov'), findsOneWidget);
    expect(find.text('7h 51m'), findsOneWidget);
    expect(find.text('93%'), findsOneWidget);
    expect(find.text('22'), findsOneWidget);
    expect(find.text('sleep is steady'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
  });

  testWidgets('Sleep Stages partial renders in the dark theme', (tester) async {
    await _pump(tester, TrendPeriod.day, partial: true, mode: TdMode.dark);

    expect(find.text('partial stages'), findsOneWidget);
    expect(find.text('timeline cut short'), findsOneWidget);
    expect(find.text('Stage totals may be low.'), findsOneWidget);
  });
}

Future<void> _pump(
  WidgetTester tester,
  TrendPeriod period, {
  bool partial = false,
  TdMode mode = TdMode.light,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 900);
  addTearDown(tester.view.reset);

  sleepController(period: period, partial: partial);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: themed(mode, TdDayState.on, const TrendsView()),
    ),
  );
  await tester.pumpAndSettle();
}
