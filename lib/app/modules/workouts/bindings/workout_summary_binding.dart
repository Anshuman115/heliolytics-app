import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/recovery_time_summary_service.dart';
import 'package:heliolytics/app/modules/workouts/controllers/workout_summary_controller.dart';

/// Registers the Workout summary controller for the activity in `id=<id>`.
class WorkoutSummaryBinding extends Bindings {
  static const String idParam = 'id';

  @override
  void dependencies() {
    final id = Get.parameters[idParam] ?? '';
    Get.lazyPut<WorkoutSummaryController>(
      () => WorkoutSummaryController(
        id: id,
        activities: Get.find<ActivitiesService>(),
        notes: Get.find<NotesService>(),
        series: Get.find<MetricSeriesService>(),
        recovery: Get.find<RecoveryTimeSummaryService>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
