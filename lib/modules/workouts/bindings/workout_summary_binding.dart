import 'package:get/get.dart';

import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/recovery_time_summary_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/modules/workouts/controllers/workout_summary_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Registers the Workout summary controller for the activity in `id=<id>`, or
/// for the phone's copy under `clientId=<clientId>` when the upload is not
/// saved yet.
class WorkoutSummaryBinding extends Bindings {
  static const String idParam = Routes.idParam;
  static const String clientIdParam = Routes.clientIdParam;

  @override
  void dependencies() {
    final clientId = Get.parameters[clientIdParam];
    final id = Get.parameters[idParam] ?? '';
    Get.lazyPut<WorkoutSummaryController>(
      () => WorkoutSummaryController(
        id: id,
        localClientId: clientId,
        recorder: clientId == null ? null : Get.find<WorkoutRecorderService>(),
        activities: Get.find<ActivitiesService>(),
        notes: Get.find<NotesService>(),
        series: Get.find<MetricSeriesService>(),
        recovery: Get.find<RecoveryTimeSummaryService>(),
        connectivity: Get.find<ConnectivityState>(),
        hrZones: Get.find<HrZonesService>(),
        syncedAt: Get.find<SyncOrchestratorService>().lastSyncDone,
      ),
    );
  }
}
