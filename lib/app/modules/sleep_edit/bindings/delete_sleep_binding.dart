import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/modules/sleep_edit/controllers/delete_sleep_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Registers the Delete sleep controller over the services from main.dart.
///
/// The delete route carries the night's day key and the session id; the
/// deleted sleep route carries neither. The delete sheet draws over the Night
/// page it was opened from, so it registers no controller of its own for it.
class DeleteSleepBinding extends Bindings {
  @override
  void dependencies() {
    final dayKey = Get.parameters[Routes.dayKeyParam];
    Get.lazyPut<DeleteSleepController>(
      () => DeleteSleepController(
        dayKey: dayKey,
        sleepId: Get.parameters[Routes.idParam],
        sleep: Get.find<SleepService>(),
        trends: TrendsService(
          dailyMetrics: Get.find<DailyMetricsService>(),
          series: Get.find<MetricSeriesService>(),
          sleep: Get.find<SleepService>(),
          activities: Get.find<ActivitiesService>(),
        ),
      ),
    );
  }
}
