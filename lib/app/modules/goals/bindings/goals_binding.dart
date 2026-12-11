import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/health/goals_service.dart';
import 'package:heliolytics/app/modules/goals/controllers/goals_controller.dart';

/// Registers the Goals controller over the services from main.dart.
class GoalsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<GoalsController>(
      () => GoalsController(goals: Get.find<GoalsService>()),
    );
  }
}
