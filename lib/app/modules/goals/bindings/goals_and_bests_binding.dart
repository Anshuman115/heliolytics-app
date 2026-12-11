import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/goals_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/rewards_service.dart';
import 'package:heliolytics/app/modules/goals/controllers/goals_and_bests_controller.dart';

/// Registers the Goals and bests controller over the services from main.dart.
class GoalsAndBestsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<GoalsAndBestsController>(
      () => GoalsAndBestsController(
        rewards: Get.find<RewardsService>(),
        goals: Get.find<GoalsService>(),
        notes: Get.find<NotesService>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
