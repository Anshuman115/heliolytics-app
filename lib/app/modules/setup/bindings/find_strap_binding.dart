import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/modules/setup/controllers/find_strap_controller.dart';

class FindStrapBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<FindStrapController>(
      () => FindStrapController(band: Get.find<BandSessionService>()),
    );
  }
}
