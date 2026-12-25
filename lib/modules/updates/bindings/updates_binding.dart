import 'package:get/get.dart';

import 'package:heliolytics/data/services/app/app_update_service.dart';
import 'package:heliolytics/data/services/app/release_service.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/modules/updates/controllers/updates_controller.dart';

/// Registers the Updates controller over the services from main.dart.
class UpdatesBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<UpdatesController>(
      () => UpdatesController(
        releases: Get.find<ReleaseService>(),
        updates: Get.find<AppUpdateService>(),
        recorder: Get.find<WorkoutRecorderService>(),
      ),
    );
  }
}
