import 'package:get/get.dart';

import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/modules/all_workouts/controllers/all_workouts_controller.dart';

/// Registers the All workouts controller.
class AllWorkoutsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<AllWorkoutsController>(
      () => AllWorkoutsController(
        activities: Get.find<ActivitiesService>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
