// ignore_for_file: deprecated_member_use

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/trends/views/trends_view.dart';

import '../../../support/getx_test_helpers.dart';
import '../../../core/support/component_harness.dart';
import 'trends_metric_fixtures.dart';

void main() {
  setUpAll(() => registerFallbackValue(TrendPeriod.day));
  tearDown(resetGetx);

  testWidgets('Temp Day draws the value, spread, series and rows', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.day);

    expect(find.text('SKIN TEMP · TODAY'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('in range'), findsOneWidget);
    expect(find.text('+0.1'), findsOneWidget);
    expect(find.text('°C from usual'), findsOneWidget);
    expect(find.text('Avg'), findsOneWidget);
    expect(find.text('Min'), findsOneWidget);
    expect(find.text('31.60'), findsOneWidget);
    expect(find.text('32.88'), findsOneWidget);
    expect(find.text('Max'), findsOneWidget);
    expect(find.text('34.05'), findsOneWidget);
    expect(find.text('MINUTE SERIES'), findsOneWidget);
    expect(find.textContaining('90 pts'), findsOneWidget);
    expect(find.textContaining('not body temperature'), findsOneWidget);
    expect(find.text('Last night'), findsOneWidget);
    expect(find.text('+0.1 °C'), findsOneWidget);
    expect(find.text('Baseline'), findsOneWidget);
    expect(find.text('0.0 °C'), findsOneWidget);
    expect(find.text('In range'), findsOneWidget);
    expect(find.text('24 nights'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
    expect(find.byType(TdHandNote), findsNothing);
  });

  testWidgets('a touch reads one minute and the arrows step from it', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.day);
    Finder reading(String clock, String degrees) =>
        find.text('$clock  $degrees °C', findRichText: true);
    final before = find.bySemanticsLabel('Reading before');
    final after = find.bySemanticsLabel('Reading after');
    final chart = tester.getRect(find.byType(LineChart));
    Offset at(double minute) =>
        Offset(chart.left + chart.width * minute / 1439, chart.center.dy);

    // The latest reading, with nothing after it.
    expect(reading('07:59', '32.89'), findsOneWidget);
    await tester.tap(after);
    await tester.pump();
    expect(reading('07:59', '32.89'), findsOneWidget);
    await tester.tap(before);
    await tester.pump();
    expect(reading('07:58', '32.88'), findsOneWidget);

    await tester.tapAt(at(345));
    await tester.pump();
    expect(reading('05:45', '32.15'), findsOneWidget);
    await tester.tap(after);
    await tester.pump();
    expect(reading('05:46', '32.16'), findsOneWidget);

    // Inside the gap the nearest reading answers, and a step crosses it.
    await tester.tapAt(at(400));
    await tester.pump();
    expect(reading('06:29', '32.59'), findsOneWidget);
    await tester.tap(after);
    await tester.pump();
    expect(reading('07:30', '32.60'), findsOneWidget);

    // A drag follows the finger and keeps its last reading, past the edge too.
    final finger = await tester.startGesture(at(450));
    await finger.moveTo(at(400));
    await finger.moveTo(at(350));
    await tester.pump();
    expect(reading('05:50', '32.20'), findsOneWidget);
    await finger.moveTo(at(-60));
    await finger.up();
    await tester.pump();
    expect(reading('05:30', '32.00'), findsOneWidget);
    await tester.tap(before);
    await tester.pump();
    expect(reading('05:30', '32.00'), findsOneWidget);
  });

  testWidgets('the arrows move the day and stop at today', (tester) async {
    await _pump(tester, TrendPeriod.day);

    await tester.tap(find.byIcon(TdIcons.chevronLeft).at(1));
    await tester.pumpAndSettle();
    expect(find.text('TODAY'), findsNothing);
    expect(find.text('SUN 29 NOV'), findsOneWidget);

    await tester.tap(find.byIcon(TdIcons.chevronRight).at(1));
    await tester.pumpAndSettle();
    expect(find.text('TODAY'), findsOneWidget);

    await tester.tap(find.byIcon(TdIcons.chevronRight).at(1));
    await tester.pumpAndSettle();
    expect(find.text('TODAY'), findsOneWidget);
  });

  testWidgets('Temp W draws the average, tiles and dot strip', (tester) async {
    await _pump(tester, TrendPeriod.week);

    expect(find.text('SKIN TEMP · 7-DAY AVG'), findsOneWidget);
    expect(find.text('+0.2'), findsWidgets);
    expect(find.text('24 Nov'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);
    // The tile, and the name of the shaded band.
    expect(find.text('In range'), findsOneWidget);
    expect(find.text('In range −0.5 to +0.5 °C'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('High'), findsOneWidget);
    expect(find.text('Low'), findsOneWidget);
    expect(find.text('THE WEEK IN DOTS'), findsOneWidget);
    expect(find.text('5 in range'), findsOneWidget);
    expect(find.byType(TdHandNote), findsNothing);
  });

  testWidgets('Temp M draws the single card, tiles and dot grid', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.month);

    expect(find.text('SKIN TEMP · 30-DAY AVG'), findsOneWidget);
    expect(find.text('+0.1'), findsWidgets);
    expect(find.text('1 Nov'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);
    expect(find.text('In range'), findsOneWidget);
    expect(find.text('In range −0.5 to +0.5 °C'), findsOneWidget);
    expect(find.text('24'), findsOneWidget);
    expect(find.text('THE MONTH IN DOTS'), findsOneWidget);
    expect(find.text('24 in range'), findsOneWidget);
    expect(find.text('steady all month'), findsOneWidget);
    expect(find.byType(TdHandNote), findsOneWidget);
    final note = tester.widget<TdHandNote>(find.byType(TdHandNote));
    expect(note.size, TdHandNoteSize.regular);
  });

  testWidgets('Temp 6M draws the six-month average, tiles and dots', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.sixMonths);

    expect(find.text('SKIN TEMP · 6-MONTH AVG'), findsOneWidget);
    expect(find.text('+0.1'), findsOneWidget);
    expect(find.text('+0.2'), findsOneWidget);
    expect(find.text('4 Jun'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);
    expect(find.text('149'), findsOneWidget);
    expect(find.text('23'), findsOneWidget);
    expect(find.text('8'), findsOneWidget);
    expect(find.text('6 MONTHS IN DOTS'), findsOneWidget);
    expect(find.text('9 in range'), findsOneWidget);
    expect(find.byType(TdHandNote), findsNothing);
  });
}

Future<void> _pump(WidgetTester tester, TrendPeriod period) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 900);
  addTearDown(tester.view.reset);

  await metricController(metric: TrendsMetric.temp, period: period);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: themed(TdMode.light, TdDayState.on, const TrendsView()),
    ),
  );
  await tester.pumpAndSettle();
}
