import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/regularity_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Registers the Regularity controller over the services from main.dart.
class RegularityBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<RegularityController>(
      () => RegularityController(
        dayKey: Get.parameters[Routes.dayKeyParam] ?? todayDayKey(),
        healthMetrics: Get.find<HealthMetricsService>(),
        series: Get.find<MetricSeriesService>(),
        notes: Get.find<NotesService>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
