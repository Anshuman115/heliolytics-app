import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/habit_age_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Registers the Habit Age controller over the services from main.dart.
class HabitAgeBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<HabitAgeController>(
      () => HabitAgeController(
        dayKey: Get.parameters[Routes.dayKeyParam] ?? todayDayKey(),
        healthMetrics: Get.find<HealthMetricsService>(),
        notes: Get.find<NotesService>(),
        profile: Get.find<ProfileService>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
