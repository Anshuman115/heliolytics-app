import 'package:get/get.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/your_normal_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/modules/body/controllers/body_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Registers the Body controller over the services from main.dart.
class BodyBinding extends Bindings {
  /// One controller per day, so a page opened over another day's shows its own.
  static String? get tag => Get.parameters[Routes.dayKeyParam];

  @override
  void dependencies() {
    Get.lazyPut<BodyController>(
      () => BodyController(
        dayKey: Get.parameters[Routes.dayKeyParam] ?? todayDayKey(),
        metrics: Get.find<DailyMetricsService>(),
        series: Get.find<MetricSeriesService>(),
        normal: Get.find<YourNormalService>(),
        notes: Get.find<NotesService>(),
        auth: Get.find<AuthKeyStorage>(),
        liveHr: Get.find<LiveHrService>(),
        sync: Get.find<SyncOrchestratorService>(),
      ),
      tag: tag,
    );
  }
}
