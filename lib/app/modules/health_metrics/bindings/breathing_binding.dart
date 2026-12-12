import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/breathing_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Registers the Breathing disturbances controller over the services from
/// main.dart.
class BreathingBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<BreathingController>(
      () => BreathingController(
        dayKey: Get.parameters[Routes.dayKeyParam] ?? todayDayKey(),
        healthMetrics: Get.find<HealthMetricsService>(),
        notes: Get.find<NotesService>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
