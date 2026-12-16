import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/strap/auth/zepp_sign_in_service.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/controllers/zepp_sign_in_controller.dart';

/// Registers the Zepp sign-in controller over the service from main.dart.
class ZeppSignInBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ZeppSignInController>(
      () => ZeppSignInController(zepp: Get.find<ZeppSignInService>()),
    );
  }
}
