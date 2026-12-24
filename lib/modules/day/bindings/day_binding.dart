import 'package:get/get.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/modules/day/controllers/day_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Registers the Day controller over the services from main.dart.
class DayBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<DayController>(
      () => DayController(
        dayKey: Get.parameters[Routes.dayKeyParam] ?? todayDayKey(),
        metrics: Get.find<DailyMetricsService>(),
        activities: Get.find<ActivitiesService>(),
        series: Get.find<MetricSeriesService>(),
        profile: Get.find<ProfileService>(),
        auth: Get.find<AuthKeyStorage>(),
        notes: Get.find<NotesService>(),
        sleep: Get.find<SleepService>(),
        trends: Get.find<TrendsService>(),
        sync: Get.find<SyncOrchestratorService>(),
      ),
    );
  }
}
