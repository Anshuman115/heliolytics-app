import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/energy_service.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/compare_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Registers the Compare controller over the services from main.dart.
class CompareBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<CompareController>(
      () => CompareController(
        metricA:
            Get.parameters[Routes.compareMetricParam] ??
            CompareController.defaultMetricA,
        dayKey: Get.parameters[Routes.dayKeyParam] ?? todayDayKey(),
        metricSeries: Get.find<MetricSeriesService>(),
        daily: Get.find<DailyMetricsService>(),
        energy: Get.find<EnergyService>(),
        healthMetrics: Get.find<HealthMetricsService>(),
        notes: Get.find<NotesService>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
