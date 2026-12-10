import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/modules/recovery/controllers/recovery_controller.dart';

class RecoveryBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<RecoveryController>(
      () => RecoveryController(Get.find<DailyMetricsService>()),
    );
  }
}
