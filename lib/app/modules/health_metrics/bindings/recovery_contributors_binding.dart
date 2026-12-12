import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/recovery_contributors_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Registers the Recovery contributors controller over the services from
/// main.dart.
class RecoveryContributorsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<RecoveryContributorsController>(
      () => RecoveryContributorsController(
        dayKey: Get.parameters[Routes.dayKeyParam] ?? todayDayKey(),
        metrics: Get.find<DailyMetricsService>(),
        normal: Get.find<YourNormalService>(),
        notes: Get.find<NotesService>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
