import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/heart_points_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Registers the Heart points controller over the services from main.dart.
class HeartPointsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<HeartPointsController>(
      () => HeartPointsController(
        dayKey: Get.parameters[Routes.dayKeyParam] ?? todayDayKey(),
        metrics: Get.find<HealthMetricsService>(),
        notes: Get.find<NotesService>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
