import 'package:get/get.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/modules/health_metrics/controllers/active_minutes_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Registers the Active minutes controller over the services from main.dart.
class ActiveMinutesBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ActiveMinutesController>(
      () => ActiveMinutesController(
        dayKey: Get.parameters[Routes.dayKeyParam] ?? todayDayKey(),
        metrics: Get.find<HealthMetricsService>(),
        notes: Get.find<NotesService>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
