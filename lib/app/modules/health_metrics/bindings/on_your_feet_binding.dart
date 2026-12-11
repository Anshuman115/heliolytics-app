import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/on_your_feet_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Registers the On your feet controller over the services from main.dart.
class OnYourFeetBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<OnYourFeetController>(
      () => OnYourFeetController(
        dayKey: Get.parameters[Routes.dayKeyParam] ?? todayDayKey(),
        metrics: Get.find<HealthMetricsService>(),
        notes: Get.find<NotesService>(),
      ),
    );
  }
}
