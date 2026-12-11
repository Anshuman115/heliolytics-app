// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_hand_note.dart';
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

  testWidgets('In bed Day draws the value, compare and last night', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.day);

    expect(find.text('TIME IN BED · LAST NIGHT'), findsOneWidget);
    expect(find.text('‹ MON 30 NOV ›'), findsOneWidget);
    expect(find.text('8.2'), findsOneWidget);
    expect(find.text('95%'), findsNWidgets(2));
    expect(find.text('VS 30-DAY AVERAGE'), findsOneWidget);
    expect(find.text('+0.1'), findsOneWidget);
    expect(find.text('steady this month'), findsOneWidget);
    expect(find.text('LAST NIGHT'), findsOneWidget);
    expect(find.text('Asleep'), findsOneWidget);
    expect(find.text('7h 46m'), findsOneWidget);
    expect(find.text('Awake'), findsOneWidget);
    expect(find.text('25m'), findsOneWidget);
    expect(find.text('Efficiency'), findsWidgets);
    expect(find.text('25m awake'), findsOneWidget);
  });

  testWidgets('In bed W draws the average, bars, tiles and dots', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.week);

    expect(find.text('TIME IN BED · 7-DAY AVG'), findsOneWidget);
    expect(find.text('8.1'), findsOneWidget);
    expect(find.text('8.2'), findsOneWidget);
    expect(find.text('24 Nov – 30 Nov'), findsOneWidget);
    expect(find.text('8h +'), findsOneWidget);
    expect(find.text('7-8h'), findsOneWidget);
    expect(find.text('< 7h'), findsOneWidget);
    expect(find.text('THE WEEK IN DOTS'), findsOneWidget);
    expect(find.text('4 long nights'), findsOneWidget);
    expect(find.text('in bed, not asleep'), findsOneWidget);
    expect(find.byType(TrendBarChart), findsOneWidget);
  });

  testWidgets('In bed M draws the month card, tiles and fixed note', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.month);

    expect(find.text('TIME IN BED · 30-DAY AVG'), findsOneWidget);
    expect(find.text('1 Nov – 30 Nov'), findsOneWidget);
    expect(find.text('THE MONTH IN DOTS'), findsOneWidget);
    expect(find.text('14 long nights'), findsOneWidget);
    expect(find.text('in bed, not asleep'), findsOneWidget);
    expect(find.byType(TdHandNote), findsOneWidget);
  });

  testWidgets('In bed 6M draws the six-month average, tiles and dots', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.sixMonths);

    expect(find.text('TIME IN BED ·\n6-MONTH AVG'), findsOneWidget);
    expect(find.text('4 Jun – 30 Nov'), findsOneWidget);
    expect(find.text('6 MONTHS IN DOTS'), findsOneWidget);
    expect(find.text('8 long nights'), findsOneWidget);
    expect(find.text('in bed, not asleep'), findsOneWidget);
  });
}

Future<void> _pump(WidgetTester tester, TrendPeriod period) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 900);
  addTearDown(tester.view.reset);

  await metricController(
    metric: TrendsMetric.inBed,
    period: period,
    notes: inBedNotes(),
  );
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: themed(TdMode.light, TdDayState.on, const TrendsView()),
    ),
  );
  await tester.pumpAndSettle();
}
