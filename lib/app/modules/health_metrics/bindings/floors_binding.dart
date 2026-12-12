import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/floors_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Registers the Floors controller over the services from main.dart.
class FloorsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<FloorsController>(
      () => FloorsController(
        dayKey: Get.parameters[Routes.dayKeyParam] ?? todayDayKey(),
        health: Get.find<HealthMetricsService>(),
        notes: Get.find<NotesService>(),
      ),
    );
  }
}
