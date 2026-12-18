// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/app/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trend_metric_parts.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';

import '../../../../support/getx_test_helpers.dart';
import '../../../core/support/component_harness.dart';
import 'trends_metric_fixtures.dart';

void main() {
  setUpAll(() => registerFallbackValue(TrendPeriod.day));
  tearDown(resetGetx);

  testWidgets('Sleep hrs Day draws the value, compare and last night', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.day);

    expect(find.text('SLEEP · LAST NIGHT'), findsOneWidget);
    expect(find.text('‹ MON 30 NOV ›'), findsOneWidget);
    expect(find.text('7.8'), findsOneWidget);
    expect(find.text('86 score'), findsOneWidget);
    expect(find.text('VS 30-DAY AVERAGE'), findsOneWidget);
    expect(find.text('+0.4'), findsOneWidget);
    expect(find.text('above your month'), findsOneWidget);
    expect(find.text('LAST NIGHT'), findsOneWidget);
    expect(find.text('Lights out'), findsOneWidget);
    expect(find.text('22:58'), findsOneWidget);
    expect(find.text('Woke'), findsOneWidget);
    expect(find.text('06:44'), findsOneWidget);
    expect(find.text('Efficiency'), findsWidgets);
    expect(find.text('95%'), findsOneWidget);
    expect(find.text('In bed'), findsWidgets);
    expect(find.text('8h 12m'), findsOneWidget);
    expect(find.text('woke twice'), findsOneWidget);
    expect(find.byType(TrendBarChart), findsNothing);
  });

  for (final (minutes, shown, line) in const <(double?, String, String?)>[
    (-24.0, '-0.4', 'below your month'),
    (24.0, '+0.4', 'above your month'),
    (0.0, '+0.0', 'steady this month'),
    (2.0, '+0.0', 'steady this month'),
    (-2.0, '+0.0', 'steady this month'),
    (null, '—', null),
  ]) {
    testWidgets('Sleep hrs Day compare line reads a $minutes min delta', (
      tester,
    ) async {
      final controller = await _pump(tester, TrendPeriod.day);
      controller.sleepHrsDay.value = SleepMetricDaySummary(
        metric: MetricDaySummary(
          dayKey: metricDayKey,
          value: 468,
          average: 444,
          delta: minutes,
        ),
        night: sleepHrsDayFixture().night,
      );
      await tester.pumpAndSettle();

      expect(find.text(shown), findsOneWidget);
      for (final word in const [
        'above your month',
        'below your month',
        'steady this month',
      ]) {
        expect(find.text(word), word == line ? findsOneWidget : findsNothing);
      }
    });
  }

  testWidgets('Sleep hrs W draws the average, bars, tiles and dots', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.week);

    expect(find.text('SLEEP · 7-DAY AVG'), findsOneWidget);
    expect(find.text('7.4'), findsOneWidget);
    expect(find.text('7.8'), findsOneWidget);
    expect(find.text('24 Nov – 30 Nov'), findsOneWidget);
    expect(find.text('24 Nov'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);
    expect(find.text('8h +'), findsOneWidget);
    expect(find.text('7-8h'), findsOneWidget);
    expect(find.text('< 7h'), findsOneWidget);
    expect(find.text('THE WEEK IN DOTS'), findsOneWidget);
    expect(find.text('3 in band'), findsOneWidget);
    expect(find.text('short Fridays'), findsOneWidget);
    expect(find.byType(TrendBarChart), findsOneWidget);
    expect(find.byType(TrendDotsCard), findsOneWidget);
  });

  testWidgets('Sleep hrs M draws the month card, tiles and note', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.month);

    expect(find.text('SLEEP · 30-DAY AVG'), findsOneWidget);
    expect(find.text('1 Nov – 30 Nov'), findsOneWidget);
    expect(find.text('THE MONTH IN DOTS'), findsOneWidget);
    expect(find.text('13 in band'), findsOneWidget);
    expect(find.text('short Fridays'), findsOneWidget);
    expect(find.byType(TdHandNote), findsOneWidget);
    final note = tester.widget<TdHandNote>(find.byType(TdHandNote));
    expect(note.size, TdHandNoteSize.regular);
  });

  testWidgets('Sleep hrs 6M draws the six-month average, tiles and dots', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.sixMonths);

    expect(find.text('SLEEP ·\n6-MONTH AVG'), findsOneWidget);
    expect(find.text('4 Jun – 30 Nov'), findsOneWidget);
    expect(find.text('Jun'), findsOneWidget);
    expect(find.text('Nov'), findsOneWidget);
    expect(find.text('6 MONTHS IN DOTS'), findsOneWidget);
    expect(find.text('10 in band'), findsOneWidget);
    expect(find.text('steady for months'), findsOneWidget);
  });
}

Future<TrendsController> _pump(WidgetTester tester, TrendPeriod period) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 900);
  addTearDown(tester.view.reset);

  final controller = await metricController(
    metric: TrendsMetric.sleepHrs,
    period: period,
    notes: sleepHrsNotes(),
  );
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: themed(TdMode.light, TdDayState.on, const TrendsView()),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}
