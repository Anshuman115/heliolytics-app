import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_session_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_setup_storage.dart';
import 'package:heliolytics/app/modules/workouts/controllers/live_distance_controller.dart';

/// Registers the Live · distance controller for the sport in `sport=<id>`.
class LiveDistanceBinding extends Bindings {
  static const String sportParam = 'sport';

  @override
  void dependencies() {
    final id = Get.parameters[sportParam] ?? 'run';
    Get.lazyPut<LiveDistanceController>(
      () => LiveDistanceController(
        sport: sportById(id) ?? sportById('run')!,
        recorder: Get.find<WorkoutRecorderService>(),
        liveHr: Get.find<LiveHrService>(),
        uploader: Get.find<WorkoutSessionService>(),
        band: Get.find<BandSessionService>(),
        setupStorage: Get.find<WorkoutSetupStorage>(),
        connectivity: Get.find<ConnectivityState>(),
        notes: Get.find<NotesService>(),
        profile: Get.find<ProfileService>(),
      ),
    );
  }
}
