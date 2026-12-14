import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/goals_service.dart';
import 'package:heliolytics/app/modules/goals/controllers/goals_controller.dart';

/// Reads the goals and keeps the sheet's draft; the services come from
/// main.dart.
class GoalsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<GoalsController>(
      () => GoalsController(
        goals: Get.find<GoalsService>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
