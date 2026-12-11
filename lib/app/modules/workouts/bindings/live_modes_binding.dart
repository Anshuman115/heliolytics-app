import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_session_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_setup_storage.dart';
import 'package:heliolytics/app/modules/workouts/controllers/live_modes_controller.dart';

/// Registers the Live · modes controller for the sport in `sport=<id>`.
class LiveModesBinding extends Bindings {
  static const String sportParam = 'sport';

  @override
  void dependencies() {
    final id = Get.parameters[sportParam] ?? 'strength';
    Get.lazyPut<LiveModesController>(
      () => LiveModesController(
        sport: sportById(id) ?? sportById('strength')!,
        recorder: Get.find<WorkoutRecorderService>(),
        liveHr: Get.find<LiveHrService>(),
        uploader: Get.find<WorkoutSessionService>(),
        band: Get.find<BandSessionService>(),
        setupStorage: Get.find<WorkoutSetupStorage>(),
        notes: Get.find<NotesService>(),
        profile: Get.find<ProfileService>(),
      ),
    );
  }
}
