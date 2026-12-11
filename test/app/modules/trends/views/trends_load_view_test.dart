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

  testWidgets('Load Day draws the value, verdict, compare and rows', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.day);

    expect(find.text('TRAINING LOAD · TODAY'), findsOneWidget);
    expect(find.text('‹ MON 30 NOV ›'), findsOneWidget);
    expect(find.text('steady'), findsOneWidget);
    expect(find.text('12.4'), findsNWidgets(2));
    expect(find.text('VS 30-DAY AVERAGE'), findsOneWidget);
    expect(find.text('+2.6'), findsOneWidget);
    expect(find.text('TRIMP'), findsNWidgets(2));
    expect(find.text('above your month'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('Steps'), findsOneWidget);
    expect(find.text('11,240'), findsOneWidget);
    expect(find.text('Zones 1-3'), findsOneWidget);
    expect(find.text('2h 05m'), findsOneWidget);
    expect(find.text('Zones 4-5'), findsOneWidget);
    expect(find.text('0h 18m'), findsOneWidget);
    expect(find.text('one hard run'), findsOneWidget);
    expect(find.byType(BarChart), findsNothing);
    expect(find.byType(TdHandNote), findsOneWidget);
  });

  testWidgets('Load W draws the average, bars, tiles and dots', (tester) async {
    await _pump(tester, TrendPeriod.week);

    expect(find.text('TRAINING LOAD · 7-DAY AVG'), findsOneWidget);
    expect(find.text('10.6'), findsOneWidget);
    expect(find.text('12.4'), findsOneWidget);
    expect(find.text('24 Nov – 30 Nov'), findsOneWidget);
    expect(find.text('Hard'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Steady'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('Easy'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('THE WEEK IN DOTS'), findsOneWidget);
    expect(find.text('4 steady'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
    expect(find.byType(TdHandNote), findsNothing);
  });

  testWidgets('Load M draws the month average, tiles, dots and note', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.month);

    expect(find.text('TRAINING LOAD · 30-DAY AVG'), findsOneWidget);
    expect(find.text('9.8'), findsOneWidget);
    expect(find.text('1 Nov – 30 Nov'), findsOneWidget);
    expect(find.text('Hard'), findsOneWidget);
    expect(find.text('6'), findsOneWidget);
    expect(find.text('Steady'), findsOneWidget);
    expect(find.text('17'), findsOneWidget);
    expect(find.text('Easy'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(find.text('THE MONTH IN DOTS'), findsOneWidget);
    expect(find.text('17 steady'), findsOneWidget);
    expect(find.text('two big days'), findsOneWidget);
    expect(find.byType(TdHandNote), findsOneWidget);
    final note = tester.widget<TdHandNote>(find.byType(TdHandNote));
    expect(note.size, TdHandNoteSize.regular);
  });

  testWidgets('Load 6M draws the six-month average, tiles and dots', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.sixMonths);

    expect(find.text('TRAINING LOAD ·\n6-MONTH AVG'), findsOneWidget);
    expect(find.text('9.1'), findsOneWidget);
    expect(find.text('12.4'), findsOneWidget);
    expect(find.text('4 Jun – 30 Nov'), findsOneWidget);
    expect(find.text('Hard'), findsOneWidget);
    expect(find.text('34'), findsOneWidget);
    expect(find.text('Steady'), findsOneWidget);
    expect(find.text('102'), findsOneWidget);
    expect(find.text('Easy'), findsOneWidget);
    expect(find.text('44'), findsOneWidget);
    expect(find.text('6 MONTHS IN DOTS'), findsOneWidget);
    expect(find.text('7 steady'), findsOneWidget);
    expect(find.byType(TdHandNote), findsNothing);
  });
}

Future<void> _pump(WidgetTester tester, TrendPeriod period) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 900);
  addTearDown(tester.view.reset);

  await metricController(
    metric: TrendsMetric.load,
    period: period,
    notes: loadNotes(),
  );
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: themed(TdMode.light, TdDayState.on, const TrendsView()),
    ),
  );
  await tester.pumpAndSettle();
}
