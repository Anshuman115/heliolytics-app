import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/goals_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/modules/sleep_plan/controllers/sleep_goal_controller.dart';

/// Registers the Sleep goal sheet controller over the services from main.dart.
class SleepGoalBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<SleepGoalController>(
      () => SleepGoalController(
        goals: Get.find<GoalsService>(),
        profile: Get.find<ProfileService>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
