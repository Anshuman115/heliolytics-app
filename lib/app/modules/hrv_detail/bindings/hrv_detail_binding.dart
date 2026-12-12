import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/modules/hrv_detail/controllers/hrv_detail_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Registers the HRV detail controller over the services from main.dart.
class HrvDetailBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<HrvDetailController>(
      () => HrvDetailController(
        dayKey: Get.parameters[Routes.dayKeyParam] ?? todayDayKey(),
        metrics: Get.find<DailyMetricsService>(),
        series: Get.find<MetricSeriesService>(),
        sleep: Get.find<SleepService>(),
        normal: Get.find<YourNormalService>(),
        notes: Get.find<NotesService>(),
        trends: TrendsService(
          dailyMetrics: Get.find<DailyMetricsService>(),
          series: Get.find<MetricSeriesService>(),
          sleep: Get.find<SleepService>(),
          activities: Get.find<ActivitiesService>(),
        ),
        auth: Get.find<AuthKeyStorage>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
