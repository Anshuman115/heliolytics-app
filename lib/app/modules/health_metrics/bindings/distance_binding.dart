import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/steps_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/distance_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Registers the Distance controller over the services from main.dart.
class DistanceBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<DistanceController>(
      () => DistanceController(
        dayKey: Get.parameters[Routes.dayKeyParam] ?? todayDayKey(),
        healthMetrics: Get.find<HealthMetricsService>(),
        steps: Get.find<StepsService>(),
        activities: Get.find<ActivitiesService>(),
        notes: Get.find<NotesService>(),
        profile: Get.find<ProfileService>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
