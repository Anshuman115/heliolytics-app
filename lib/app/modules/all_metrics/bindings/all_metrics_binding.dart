import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/all_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/modules/all_metrics/controllers/all_metrics_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Registers the All metrics controller over the services from main.dart.
class AllMetricsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<AllMetricsController>(
      () => AllMetricsController(
        dayKey: Get.parameters[Routes.dayKeyParam] ?? todayDayKey(),
        service: Get.find<AllMetricsService>(),
        series: Get.find<MetricSeriesService>(),
        notes: Get.find<NotesService>(),
        auth: Get.find<AuthKeyStorage>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
