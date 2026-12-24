import 'package:get/get.dart';

import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/modules/profile_extras/controllers/profile_extras_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Registers the Profile extras controller over the services from main.dart.
class ProfileExtrasBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ProfileExtrasController>(
      () => ProfileExtrasController(
        profile: Get.find<ProfileService>(),
        connectivity: Get.find<ConnectivityState>(),
        confirmingActivity: Get.parameters[Routes.confirmParam] == 'activity',
      ),
    );
  }
}
