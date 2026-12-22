import 'package:get/get.dart';

import 'package:heliolytics/data/services/api/server_sign_in.dart';
import 'package:heliolytics/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/modules/server/controllers/server_controller.dart';

class ServerBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ServerController>(
      () => ServerController(
        signIn: Get.find<ServerSignIn>(),
        setup: Get.find<SetupStateService>(),
      ),
    );
  }
}
