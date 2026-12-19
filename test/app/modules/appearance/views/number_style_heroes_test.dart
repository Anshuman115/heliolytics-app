// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_verdict.dart';
import 'package:heliolytics/app/core/widgets/td_dot_digits.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/number_style.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/services/storage/number_style_storage.dart';
import 'package:heliolytics/app/modules/health_metrics/views/steps_view.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/sleep_plan_view.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_view.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../../../../support/memory_settings.dart';
import '../../health_metrics/health_metrics_test_support.dart';
import '../../sleep_plan/views/sleep_plan_view_support.dart';
import '../../today/today_test_support.dart';
import '../../trends/views/trends_metric_fixtures.dart';

NumberStyleStorage _dots() {
  final storage = NumberStyleStorage(testSettings);
  storage.style.value = NumberStyle.dots;
  Get.put<NumberStyleStorage>(storage, permanent: true);
  return storage;
}

Future<void> _pump(WidgetTester tester, Widget screen) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(TdMode.light, TdDayState.on, screen),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

TdDotDigits _number(WidgetTester tester) =>
    tester.widget<TdDotDigits>(find.byType(TdDotDigits));

void main() {
  setUpAll(() async {
    await loadOpenPencilFonts();
    registerFallbackValue(const DayBundle());
  });
  tearDown(resetGetx);

  testWidgets('Today draws the recovery score as dots and keeps its verdict', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final fixture = openPencilGoodMorning();
    Get.put(fixture.put());
    addTearDown(() => Get.delete<TodayController>(force: true));
    _dots();

    await _pump(tester, const TodayView());

    expect(_number(tester).digits, '84');
    expect(find.bySemanticsLabel(RegExp(r'\b84\b')), findsWidgets);
    expect(find.text('84'), findsNothing);
    expect(find.byType(TdVerdict), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a withheld score draws no dots', (tester) async {
    final fixture = openPencilNoReadiness();
    Get.put(fixture.put());
    addTearDown(() => Get.delete<TodayController>(force: true));
    _dots();

    await _pump(tester, const TodayView());

    expect(find.byType(TdDotDigits), findsNothing);
  });

  testWidgets('switching back to Plain redraws the mounted Today hero', (
    tester,
  ) async {
    final fixture = openPencilGoodMorning();
    Get.put(fixture.put());
    addTearDown(() => Get.delete<TodayController>(force: true));
    final storage = _dots();
    await _pump(tester, const TodayView());
    expect(find.byType(TdDotDigits), findsOneWidget);

    await storage.setStyle(NumberStyle.plain);
    await tester.pump();

    expect(find.byType(TdDotDigits), findsNothing);
    expect(find.text('84'), findsOneWidget);
  });

  testWidgets('Steps draws 7,480 as dots and keeps its chip and labels', (
    tester,
  ) async {
    StepsFixture.hourlyBars().put();
    _dots();

    await _pump(tester, const StepsView());

    expect(_number(tester).digits, '7,480');
    expect(find.text('7,480'), findsNothing);
    expect(find.text('Ahead'), findsOneWidget);
    expect(find.text('Goal 10,000'), findsOneWidget);
    expect(find.text('STEPS \u00b7 BY 15:10'), findsOneWidget);
    expect(find.text('Met'), findsOneWidget);
  });

  testWidgets('Sleep plan draws lights out as dots and keeps its sub line', (
    tester,
  ) async {
    SleepPlanFixture.set().put();
    _dots();

    await _pump(tester, const SleepPlanView());

    expect(_number(tester).digits, '22:45');
    expect(find.text('22:45'), findsNothing);
    expect(find.text('Lights out'), findsOneWidget);
    expect(find.text('WAKE TIMES'), findsOneWidget);
  });

  testWidgets('Trends Breath draws the month average as dots with its unit', (
    tester,
  ) async {
    metricControllerSync(
      metric: TrendsMetric.breath,
      period: TrendPeriod.month,
    );
    _dots();

    await _pump(tester, const TrendsView());

    expect(_number(tester).digits, '14.7');
    expect(find.text('14.7'), findsNothing);
    expect(find.text('br/min'), findsOneWidget);
    expect(find.text('AVERAGE \u00b7 30 DAYS'), findsOneWidget);
    expect(find.text('13.8'), findsOneWidget);
  });
}
