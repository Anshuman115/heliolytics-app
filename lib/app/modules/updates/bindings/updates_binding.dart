import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/app/app_update_capabilities_service.dart';
import 'package:heliolytics/app/data/services/app/app_version_service.dart';
import 'package:heliolytics/app/data/services/app/release_service.dart';
import 'package:heliolytics/app/data/services/storage/update_check_storage.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/modules/updates/controllers/updates_controller.dart';

/// Registers the Updates controller over the services from main.dart.
class UpdatesBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<UpdatesController>(
      () => UpdatesController(
        releases: Get.find<ReleaseService>(),
        capabilities: Get.find<AppUpdateCapabilitiesService>(),
        version: Get.find<AppVersionService>(),
        storage: Get.find<UpdateCheckStorage>(),
        connectivity: Get.find<ConnectivityState>(),
        recorder: Get.find<WorkoutRecorderService>(),
      ),
    );
  }
}
