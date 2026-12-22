import 'package:get/get.dart';

import 'package:heliolytics/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/modules/setup/controllers/permission_controller.dart';

class PermissionBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<PermissionController>(
      () => PermissionController(permissions: Get.find<SetupPermissions>()),
    );
  }
}
