// ignore_for_file: deprecated_member_use

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';

import '../../../../support/getx_test_helpers.dart';
import '../../../core/support/component_harness.dart';
import 'trends_metric_fixtures.dart';

void main() {
  setUpAll(() => registerFallbackValue(TrendPeriod.day));
  tearDown(resetGetx);

  testWidgets('Avg HR Day draws the value, chip, spread and minute series', (
    tester,
  ) async {
    await _pump(tester);

    expect(find.text('AVG HR · TODAY'), findsOneWidget);
    expect(find.text('‹ MON 30 NOV ›'), findsOneWidget);
    expect(find.text('normal'), findsOneWidget);
    expect(find.text('68'), findsNWidgets(2));
    expect(find.text('bpm'), findsOneWidget);
    expect(find.text('MINUTE SERIES'), findsOneWidget);
    expect(find.text('Avg'), findsOneWidget);
    expect(find.text('Min'), findsOneWidget);
    expect(find.text('48'), findsOneWidget);
    expect(find.text('Max'), findsOneWidget);
    expect(find.text('176'), findsOneWidget);
    expect(find.text('00:00'), findsOneWidget);
    expect(find.text('1,280 pts'), findsOneWidget);
    expect(find.text('23:59'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
    expect(find.text('68 bpm across the day'), findsOneWidget);
    final note = tester.widget<TdHandNote>(find.byType(TdHandNote));
    expect(note.size, TdHandNoteSize.regular);
  });

  testWidgets('Avg HR any other period draws the trend-disabled frame', (
    tester,
  ) async {
    await _pump(tester, disabled: true);

    expect(find.text('W / M / 6M are off for this metric'), findsOneWidget);
    expect(find.text('AVG HR · TODAY'), findsOneWidget);
    expect(find.text('‹ MON 30 NOV ›'), findsOneWidget);
    expect(find.text('normal'), findsOneWidget);
    expect(find.text('LONG-RANGE TREND'), findsOneWidget);
    expect(find.text('No long-range trend'), findsOneWidget);
    expect(find.text('Day view only for this metric.'), findsOneWidget);
    expect(find.text('one day at a time'), findsOneWidget);
    expect(find.byType(LineChart), findsNothing);
  });
}

Future<void> _pump(WidgetTester tester, {bool disabled = false}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 900);
  addTearDown(tester.view.reset);

  final controller = await metricController(
    metric: TrendsMetric.avgHr,
    period: TrendPeriod.day,
    notes: avgHrNotes(),
  );
  if (disabled) await controller.selectPeriod(TrendPeriod.week);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: themed(TdMode.light, TdDayState.on, const TrendsView()),
    ),
  );
  await tester.pumpAndSettle();
}
