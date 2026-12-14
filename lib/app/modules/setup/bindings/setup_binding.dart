import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/zepp_sign_in_service.dart';
import 'package:heliolytics/app/modules/setup/controllers/setup_controller.dart';

class SetupBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<SetupController>(
      () => SetupController(
        setup: Get.find<SetupStateService>(),
        zepp: Get.find<ZeppSignInService>(),
      ),
    );
  }
}
