import 'package:get/get.dart';

import 'package:heliolytics/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/modules/setup/controllers/setup_controller.dart';

class SetupBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<SetupController>(
      () => SetupController(setup: Get.find<SetupStateService>()),
    );
  }
}
