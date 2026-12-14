import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/modules/profile_extras/controllers/profile_extras_controller.dart';

/// Registers the Profile extras controller over the services from main.dart.
class ProfileExtrasBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ProfileExtrasController>(
      () => ProfileExtrasController(
        profile: Get.find<ProfileService>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
