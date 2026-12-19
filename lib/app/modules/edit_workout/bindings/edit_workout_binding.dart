import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/edit_workout_request.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/modules/edit_workout/controllers/edit_workout_controller.dart';

/// Registers the Edit workout controller for the request in the route
/// argument. A bare link with no request opens the add sheet on today.
class EditWorkoutBinding extends Bindings {
  @override
  void dependencies() {
    final arguments = Get.arguments;
    final request = arguments is EditWorkoutRequest
        ? arguments
        : EditWorkoutRequest.add(dayKey: todayDayKey());
    Get.lazyPut<EditWorkoutController>(
      () => EditWorkoutController(
        request: request,
        activities: Get.find<ActivitiesService>(),
        series: Get.find<MetricSeriesService>(),
        hrZones: Get.find<HrZonesService>(),
        recorder: Get.find<WorkoutRecorderService>(),
      ),
    );
  }
}
