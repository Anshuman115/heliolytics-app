import 'package:get/get.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/recovery_time_summary_service.dart';
import 'package:heliolytics/modules/activity/controllers/activity_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Registers the Activity page controller over the services from main.dart.
///
/// The route carries the day. The workout itself arrives as a route argument
/// (an [ActivityMetric]); without one the page reads the day's workout.
class ActivityBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ActivityController>(() {
      final arguments = Get.arguments;
      return ActivityController(
        dayKey: Get.parameters[Routes.dayKeyParam] ?? todayDayKey(),
        activity: arguments is ActivityMetric ? arguments : null,
        activities: Get.find<ActivitiesService>(),
        series: Get.find<MetricSeriesService>(),
        notes: Get.find<NotesService>(),
        zones: Get.find<HrZonesService>(),
        recovery: Get.find<RecoveryTimeSummaryService>(),
      );
    });
  }
}
