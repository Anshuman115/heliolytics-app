// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/app/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';

import '../../../../support/getx_test_helpers.dart';
import '../../../core/support/component_harness.dart';
import 'trends_metric_fixtures.dart';

void main() {
  setUpAll(() => registerFallbackValue(TrendPeriod.day));
  tearDown(resetGetx);

  testWidgets('Calories Day draws the value, compare, workout rows and note', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.day);

    expect(find.text('WORKOUT KCAL · TODAY'), findsOneWidget);
    expect(find.text('‹ MON 30 NOV ›'), findsOneWidget);
    expect(find.text('2 sessions'), findsOneWidget);
    expect(find.text('540'), findsOneWidget);
    expect(find.text('kcal'), findsWidgets);
    expect(find.text('VS 30-DAY AVERAGE'), findsOneWidget);
    expect(find.text('+128'), findsOneWidget);
    expect(find.text('above your month'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('Running'), findsOneWidget);
    expect(find.text('412 kcal'), findsOneWidget);
    expect(find.text('Yoga'), findsOneWidget);
    expect(find.text('128 kcal'), findsOneWidget);
    expect(find.text('Day total'), findsOneWidget);
    expect(find.text('2,480 kcal'), findsOneWidget);
    expect(find.text('two sessions logged'), findsOneWidget);
    final note = tester.widget<TdHandNote>(find.byType(TdHandNote));
    expect(note.size, TdHandNoteSize.regular);
  });

  for (final (delta, shown, line) in const <(double?, String, String?)>[
    (-128.0, '-128', 'below your month'),
    (128.0, '+128', 'above your month'),
    (0.0, '+0', 'steady this month'),
    (0.4, '+0', 'steady this month'),
    (-0.4, '+0', 'steady this month'),
    (null, '—', null),
  ]) {
    testWidgets('Calories Day compare line reads a $delta kcal delta', (
      tester,
    ) async {
      final controller = await _pump(tester, TrendPeriod.day);
      controller.caloriesDay.value = CaloriesDaySummary(
        metric: MetricDaySummary(
          dayKey: metricDayKey,
          value: 540,
          average: 412,
          delta: delta,
        ),
        workoutCount: 2,
        dayTotalKcal: 2480,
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

  testWidgets('Calories W draws the average, tiles, dots and fixed note', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.week);

    expect(find.text('WORKOUT KCAL · 7-DAY AVG'), findsOneWidget);
    expect(find.text('442'), findsOneWidget);
    expect(find.text('578'), findsOneWidget);
    expect(find.text('24 Nov – 30 Nov'), findsOneWidget);
    expect(find.text('500 +'), findsOneWidget);
    expect(find.text('300-500'), findsOneWidget);
    expect(find.text('< 300'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('THE WEEK IN DOTS'), findsOneWidget);
    expect(find.text('2 big days'), findsOneWidget);
    expect(find.text('workouts only'), findsOneWidget);
    expect(find.text('two sessions logged'), findsNothing);
  });

  testWidgets('Calories M draws the average, tiles, dot grid and fixed note', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.month);

    expect(find.text('WORKOUT KCAL · 30-DAY AVG'), findsOneWidget);
    expect(find.text('412'), findsOneWidget);
    expect(find.text('540'), findsOneWidget);
    expect(find.text('1 Nov – 30 Nov'), findsOneWidget);
    expect(find.text('13'), findsOneWidget);
    expect(find.text('15'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('THE MONTH IN DOTS'), findsOneWidget);
    expect(find.text('13 big days'), findsOneWidget);
    expect(find.text('workouts only'), findsOneWidget);
  });

  testWidgets('Calories 6M draws the mean, tiles, dots and fixed note', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.sixMonths);

    expect(find.text('WORKOUT KCAL ·\n6-MONTH AVG'), findsOneWidget);
    expect(find.text('432'), findsOneWidget);
    expect(find.text('4 Jun – 30 Nov'), findsOneWidget);
    expect(find.text('52'), findsOneWidget);
    expect(find.text('78'), findsOneWidget);
    expect(find.text('50'), findsOneWidget);
    expect(find.text('6 MONTHS IN DOTS'), findsOneWidget);
    expect(find.text('4 big'), findsOneWidget);
    expect(find.text('workouts only'), findsOneWidget);
  });
}

Future<TrendsController> _pump(WidgetTester tester, TrendPeriod period) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 900);
  addTearDown(tester.view.reset);

  final controller = await metricController(
    metric: TrendsMetric.calories,
    period: period,
    notes: caloriesNotes(),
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
