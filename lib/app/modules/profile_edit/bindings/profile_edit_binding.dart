import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/app/modules/profile_edit/controllers/profile_edit_controller.dart';

/// Registers the Profile edit controller over the services from main.dart.
class ProfileEditBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ProfileEditController>(
      () => ProfileEditController(
        profile: Get.find<ProfileService>(),
        storage: Get.find<UserProfileStorage>(),
        connectivity: Get.find<ConnectivityState>(),
      ),
    );
  }
}
