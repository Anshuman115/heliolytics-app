import 'package:get/get.dart';

import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/steps_service.dart';
import 'package:heliolytics/data/services/health/week_summary_service.dart';
import 'package:heliolytics/modules/today/controllers/your_week_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Only the detail route needs the full week. Today already has its summary.
class YourWeekBinding extends Bindings {
  static const String tag = 'yourWeekPage';

  @override
  void dependencies() {
    final dayKey = Get.parameters[Routes.dayKeyParam];
    Get.lazyPut<YourWeekController>(
      () => YourWeekController(
        week: Get.find<WeekSummaryService>(),
        metrics: Get.find<DailyMetricsService>(),
        steps: Get.find<StepsService>(),
        activities: Get.find<ActivitiesService>(),
        notes: Get.find<NotesService>(),
        connectivity: Get.find<ConnectivityState>(),
        dayKey: dayKey,
      ),
      tag: tag,
    );
  }
}
