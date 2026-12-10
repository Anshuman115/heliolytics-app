import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/app/modules/setup/controllers/permission_controller.dart';

class PermissionBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<PermissionController>(
      () => PermissionController(permissions: Get.find<SetupPermissions>()),
    );
  }
}
