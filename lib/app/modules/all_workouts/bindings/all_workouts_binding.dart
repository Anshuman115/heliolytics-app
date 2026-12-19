import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/modules/all_workouts/controllers/all_workouts_controller.dart';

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
