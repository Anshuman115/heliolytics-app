import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/modules/setup/controllers/connect_controller.dart';

class ConnectBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ConnectController>(
      () => ConnectController(band: Get.find<BandSessionService>()),
    );
  }
}
