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
    // The hero and the average tile, both signed.
    expect(find.text('+0.1'), findsNWidgets(2));
    expect(find.text('°C'), findsOneWidget);
    expect(find.text('Avg'), findsOneWidget);
    expect(find.text('Min'), findsOneWidget);
    expect(find.text('\u22120.2'), findsOneWidget);
    expect(find.text('Max'), findsOneWidget);
    expect(find.text('+0.4'), findsOneWidget);
    expect(find.text('MINUTE SERIES'), findsOneWidget);
    expect(find.textContaining('412 pts'), findsOneWidget);
    expect(find.text('Last night'), findsOneWidget);
    expect(find.text('+0.1 °C'), findsOneWidget);
    expect(find.text('Baseline'), findsOneWidget);
    expect(find.text('0.0 °C'), findsOneWidget);
    expect(find.text('In range'), findsOneWidget);
    expect(find.text('24 nights'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
    expect(find.byType(TdHandNote), findsNothing);
  });

  testWidgets('the arrows move the day and stop at today', (tester) async {
    await _pump(tester, TrendPeriod.day);

    await tester.tap(find.byIcon(TdIcons.chevronLeft).last);
    await tester.pumpAndSettle();
    expect(find.text('TODAY'), findsNothing);
    expect(find.text('SUN 29 NOV'), findsOneWidget);

    await tester.tap(find.byIcon(TdIcons.chevronRight).last);
    await tester.pumpAndSettle();
    expect(find.text('TODAY'), findsOneWidget);

    await tester.tap(find.byIcon(TdIcons.chevronRight).last);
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
