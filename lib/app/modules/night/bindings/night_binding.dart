import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Registers the Night controller over the services from main.dart.
class NightBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<NightController>(
      () => NightController(
        dayKey: Get.parameters[Routes.dayKeyParam] ?? todayDayKey(),
        trends: TrendsService(
          dailyMetrics: Get.find<DailyMetricsService>(),
          series: Get.find<MetricSeriesService>(),
          sleep: Get.find<SleepService>(),
          activities: Get.find<ActivitiesService>(),
        ),
        notes: Get.find<NotesService>(),
        sleep: Get.find<SleepService>(),
      ),
    );
  }
}
