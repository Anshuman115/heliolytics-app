// ignore_for_file: deprecated_member_use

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

  testWidgets('Efficiency Day draws the value, chip and last night rows', (
    tester,
  ) async {
    await _pump(tester);

    expect(find.text('EFFICIENCY · LAST NIGHT'), findsOneWidget);
    expect(find.text('‹ MON 30 NOV ›'), findsOneWidget);
    expect(find.text('good'), findsOneWidget);
    expect(find.text('95'), findsOneWidget);
    expect(find.text('%'), findsOneWidget);
    expect(find.text('LAST NIGHT'), findsOneWidget);
    expect(find.text('Asleep'), findsOneWidget);
    expect(find.text('7h 46m'), findsOneWidget);
    expect(find.text('Awake'), findsOneWidget);
    expect(find.text('25m'), findsOneWidget);
    expect(find.text('In bed'), findsOneWidget);
    expect(find.text('8h 12m'), findsOneWidget);
    expect(find.text('Deep + REM'), findsOneWidget);
    expect(find.text('3h 30m'), findsOneWidget);
    expect(find.text('five percent awake'), findsOneWidget);
    final note = tester.widget<TdHandNote>(find.byType(TdHandNote));
    expect(note.size, TdHandNoteSize.regular);
  });

  testWidgets('Efficiency any other period draws the trend-disabled frame', (
    tester,
  ) async {
    await _pump(tester, disabled: true);

    expect(find.text('W / M / 6M are off for this metric'), findsOneWidget);
    expect(find.text('EFFICIENCY · LAST NIGHT'), findsOneWidget);
    expect(find.text('‹ MON 30 NOV ›'), findsOneWidget);
    expect(find.text('good'), findsOneWidget);
    expect(find.text('LONG-RANGE TREND'), findsOneWidget);
    expect(find.text('No long-range trend'), findsOneWidget);
    expect(find.text('Day view only for this metric.'), findsOneWidget);
    expect(find.text('night by night'), findsOneWidget);
    expect(find.text('LAST NIGHT'), findsNothing);
  });
}

Future<void> _pump(WidgetTester tester, {bool disabled = false}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 900);
  addTearDown(tester.view.reset);

  final controller = await metricController(
    metric: TrendsMetric.efficiency,
    period: TrendPeriod.day,
    notes: efficiencyNotes(),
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
