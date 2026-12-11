// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/hrv_trend_view.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../support/getx_test_helpers.dart';
import '../modules/trends/views/trends_metric_fixtures.dart';
import '../modules/trends/views/trends_recovery_fixtures.dart';

class _TrendsRouteBinding extends Bindings {
  @override
  void dependencies() {
    final service = MockTrendsService();
    when(() => service.hrvDay(any())).thenAnswer((_) async => hrvDayFixture());
    when(
      () => service.hrvTrend(
        dayKey: any(named: 'dayKey'),
        period: any(named: 'period'),
      ),
    ).thenAnswer(
      (invocation) async =>
          hrvTrendFixture(invocation.namedArguments[#period] as TrendPeriod),
    );
    when(
      () => service.sdnn(
        dayKey: any(named: 'dayKey'),
        period: any(named: 'period'),
      ),
    ).thenAnswer(
      (invocation) async =>
          sdnnFixture(invocation.namedArguments[#period] as TrendPeriod),
    );
    final normal = MockYourNormalService();
    when(
      () => normal.fetchDay(any()),
    ).thenAnswer((_) async => yourNormalFixture());

    Get.lazyPut<TrendsController>(
      () => TrendsController(
        service,
        notes: notesService(),
        today: () => '2026-12-01',
        initialMetric: Get.parameters[Routes.trendsMetricParam],
        initialDay: Get.parameters[Routes.trendsDayParam],
        normal: normal,
      ),
    );
  }
}

void main() {
  setUpAll(() => registerFallbackValue(TrendPeriod.day));
  tearDown(resetGetx);

  test('the metric route builds the Trends link with metric and day', () {
    expect(
      Routes.metric('2026-11-30', 'hrv'),
      '/trends?metric=hrv&day=2026-11-30',
    );
  });

  Future<void> open(WidgetTester tester, String dayKey, String metricId) async {
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          GetPage<void>(
            name: Routes.trends,
            page: () => const TrendsView(),
            binding: _TrendsRouteBinding(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    Get.toNamed<void>(Routes.metric(dayKey, metricId));
    await tester.pumpAndSettle();
  }

  testWidgets('the trends route opens HRV Day on the day in the link', (
    tester,
  ) async {
    await open(tester, '2026-11-30', 'hrv');

    final controller = Get.find<TrendsController>();
    expect(controller.metric.value, TrendsMetric.hrv);
    expect(controller.dayKey.value, '2026-11-30');
    expect(controller.period.value, TrendPeriod.day);
    expect(controller.screenState, TrendsScreenState.hrvDay);
    expect(find.byType(HrvTrendView), findsOneWidget);
  });

  testWidgets('an old metric id opens its Trends metric', (tester) async {
    await open(tester, '2026-11-30', 'continuous_hr');

    final controller = Get.find<TrendsController>();
    expect(controller.metric.value, TrendsMetric.heartRate);
    expect(controller.dayKey.value, '2026-11-30');
  });

  testWidgets('an unknown metric id opens the unknown-metric state', (
    tester,
  ) async {
    await open(tester, '2026-11-30', 'skin_temp_v2');

    final controller = Get.find<TrendsController>();
    expect(controller.screenState, TrendsScreenState.unknownMetric);
    expect(controller.dayKey.value, '2026-11-30');
    expect(find.text('Unknown metric'), findsOneWidget);
    expect(find.text('metric: skin_temp_v2'), findsOneWidget);
  });
}
