import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/your_normal_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Registers the Your normal controller over the services from main.dart.
class YourNormalBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<YourNormalController>(
      () => YourNormalController(
        dayKey: Get.parameters[Routes.dayKeyParam] ?? todayDayKey(),
        normal: Get.find<YourNormalService>(),
        trends: Get.find<TrendsService>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
