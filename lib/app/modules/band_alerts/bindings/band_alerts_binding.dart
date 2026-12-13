import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/modules/band_alerts/controllers/band_alerts_controller.dart';

/// Registers the Band alerts controller over the services from main.dart.
class BandAlertsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<BandAlertsController>(
      () => BandAlertsController(
        alerts: Get.find<BandAlertsService>(),
        band: Get.find<BandSessionService>(),
      ),
    );
  }
}
