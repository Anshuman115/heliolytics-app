import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/steps_service.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/steps_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Registers the Steps controller over the services from main.dart.
class StepsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<StepsController>(
      () => StepsController(
        dayKey: Get.parameters[Routes.dayKeyParam] ?? todayDayKey(),
        metrics: Get.find<DailyMetricsService>(),
        steps: Get.find<StepsService>(),
        notes: Get.find<NotesService>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
