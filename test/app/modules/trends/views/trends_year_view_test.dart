// ignore_for_file: deprecated_member_use
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';

import '../../../../support/fixed_today.dart';
import '../../../../support/getx_test_helpers.dart';
import '../../../core/support/component_harness.dart';
import 'trends_metric_fixtures.dart';
import 'trends_recovery_fixtures.dart';

void main() {
  tearDown(resetGetx);

  testWidgets('HRV Y shows its own year without the readiness counts', (
    tester,
  ) async {
    final service = MockTrendsService();
    when(() => service.hrvDay(any())).thenAnswer((_) async => hrvDayFixture());
    when(
      () => service.metricYear('hrv', now: any(named: 'now')),
    ).thenAnswer((_) async => recoveryYearFixture());
    final controller = _controller(service, 'hrv');

    await _pump(tester, controller);
    await tester.tap(find.text('Y'));
    await tester.pumpAndSettle();

    expect(controller.period.value, TrendPeriod.year);
    verify(() => service.metricYear('hrv', now: any(named: 'now'))).called(1);
    expect(find.text('HRV · AVERAGE · 12 MONTHS'), findsOneWidget);
    expect(find.text('ms'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
    expect(find.text('Good weeks'), findsNothing);
  });

  testWidgets('Y is drawn off and does nothing on SpO2', (tester) async {
    final service = MockTrendsService();
    when(
      () => service.spo2Day(any()),
    ).thenAnswer((_) async => spo2DayFixture());
    final controller = _controller(service, 'spo2');

    await _pump(tester, controller);
    final dim = tester.element(find.text('Y')).td.dim;
    expect(tester.widget<Text>(find.text('Y')).style?.color, dim);
    await tester.tap(find.text('Y'));
    await tester.pumpAndSettle();

    expect(controller.period.value, TrendPeriod.day);
    verifyNever(() => service.metricYear(any(), now: any(named: 'now')));
  });

  testWidgets('Y is drawn live on HRV', (tester) async {
    final service = MockTrendsService();
    when(() => service.hrvDay(any())).thenAnswer((_) async => hrvDayFixture());
    final controller = _controller(service, 'hrv');

    await _pump(tester, controller);

    final td = tester.element(find.text('Y')).td;
    expect(tester.widget<Text>(find.text('Y')).style?.color, td.ink);
  });
}

TrendsController _controller(MockTrendsService service, String metric) {
  final controller = TrendsController(
    service,
    notes: notesService(),
    dayKeys: fixedToday(recoveryDayKey),
    initialMetric: metric,
  );
  Get.put(controller);
  return controller;
}

Future<void> _pump(WidgetTester tester, TrendsController controller) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 900);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: themed(TdMode.light, TdDayState.on, const TrendsView()),
    ),
  );
  await tester.pumpAndSettle();
}
