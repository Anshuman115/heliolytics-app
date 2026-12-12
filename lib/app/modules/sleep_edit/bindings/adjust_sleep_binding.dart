import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/modules/sleep_edit/controllers/adjust_sleep_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Registers the Sleep times controller over the services from main.dart.
class AdjustSleepBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<AdjustSleepController>(
      () => AdjustSleepController(
        sleepId: Get.parameters[Routes.idParam],
        sleep: Get.find<SleepService>(),
        notes: Get.find<NotesService>(),
        series: Get.find<MetricSeriesService>(),
      ),
    );
  }
}
