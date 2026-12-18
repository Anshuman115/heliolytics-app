import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/app/modules/hr_zones/controllers/hr_zones_controller.dart';

/// Reads and saves the heart-rate zones through the one provider; the
/// provider comes from main.dart.
class HrZonesBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<HrZonesController>(
      () => HrZonesController(hrZones: Get.find<HrZonesService>()),
    );
  }
}
