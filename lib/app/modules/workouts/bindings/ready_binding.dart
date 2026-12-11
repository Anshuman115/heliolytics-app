import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_plans_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_setup_storage.dart';
import 'package:heliolytics/app/modules/workouts/controllers/ready_controller.dart';

/// Registers the Ready controller for the sport in `sport=<id>`.
class ReadyBinding extends Bindings {
  static const String sportParam = 'sport';

  @override
  void dependencies() {
    final id = Get.parameters[sportParam] ?? 'run';
    Get.lazyPut<ReadyController>(
      () => ReadyController(
        sport: sportById(id) ?? sportById('run')!,
        activities: Get.find<ActivitiesService>(),
        plans: Get.find<WorkoutPlansService>(),
        setupStorage: Get.find<WorkoutSetupStorage>(),
        notes: Get.find<NotesService>(),
        liveHr: Get.find<LiveHrService>(),
        band: Get.find<BandSessionService>(),
        connectivity: Get.find<ConnectivityState>(),
        profile: Get.find<ProfileService>(),
      ),
    );
  }
}
