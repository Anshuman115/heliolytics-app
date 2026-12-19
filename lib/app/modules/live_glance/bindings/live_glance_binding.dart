import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_live_glance.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_setup_storage.dart';
import 'package:heliolytics/app/modules/live_glance/controllers/live_glance_controller.dart';

/// Registers the live glance controller over the services from main.dart.
///
/// The shell owns it, so all three tabs and Today read the same live workout.
class LiveGlanceBinding extends Bindings {
  @override
  void dependencies() {
    Get.put<LiveGlanceController>(create());
  }

  /// The controller over the services main.dart registers.
  static LiveGlanceController create() => LiveGlanceController(
    recorder: Get.find<WorkoutRecorderService>(),
    liveHr: Get.find<LiveHrService>(),
    setupStorage: Get.find<WorkoutSetupStorage>(),
    band: Get.find<BandSessionService>(),
    glance: Get.isRegistered<WorkoutLiveGlanceService>()
        ? Get.find<WorkoutLiveGlanceService>()
        : null,
  );
}
