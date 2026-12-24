import 'package:get/get.dart';

import 'package:heliolytics/data/services/strap/workout/strap_detection_service.dart';
import 'package:heliolytics/modules/strap_workout_detection/controllers/strap_workout_detection_controller.dart';

/// Registers the Workout detection controller over the service from main.dart.
class StrapWorkoutDetectionBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<StrapWorkoutDetectionController>(
      () => StrapWorkoutDetectionController(
        detection: Get.find<StrapDetectionService>(),
      ),
    );
  }
}
