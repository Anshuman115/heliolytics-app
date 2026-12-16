// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/modules/hrv_detail/controllers/hrv_detail_controller.dart';
import 'package:heliolytics/app/modules/hrv_detail/views/hrv_detail_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../support/getx_test_helpers.dart';
import '../../support/setup_state_support.dart';
import '../modules/hrv_detail/hrv_detail_test_support.dart';
import '../../support/test_api_config.dart';

class _StubActivities extends ActivitiesService {
  _StubActivities() : super(testApiConfig);

  @override
  Future<List<ActivityMetric>> fetchDay(String dayKey) async => const [];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();


  setUp(() {
    Get.put(setupStateFor(), permanent: true);
  });

  tearDown(() {
    resetGetx();
  });

  testWidgets('the hrv route opens the page for the day in the path', (
    tester,
  ) async {
    final fixture = Fixture();
    fixture.put();
    Get.put<DailyMetricsService>(fixture.metrics);
    Get.put<MetricSeriesService>(fixture.seriesService);
    Get.put<SleepService>(fixture.sleepService);
    Get.put<YourNormalService>(fixture.normalService);
    Get.put<NotesService>(fixture.notesService);
    Get.put<AuthKeyStorage>(fixture.auth);
    Get.put(fixture.connectivity);
    Get.put<ActivitiesService>(_StubActivities());
    Get.put(
      TrendsService(
        dailyMetrics: Get.find<DailyMetricsService>(),
        series: Get.find<MetricSeriesService>(),
        sleep: Get.find<SleepService>(),
        activities: Get.find<ActivitiesService>(),
      ),
    );

    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.hrvPattern,
    );
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          page,
        ],
      ),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(Routes.hrvDetailFor('2026-11-27'));
    await tester.pumpAndSettle();

    expect(find.byType(HrvDetailView), findsOneWidget);
    expect(Get.find<HrvDetailController>().selectedDayKey.value, '2026-11-27');
  });
}
