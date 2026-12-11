import 'package:get/get.dart';

import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';

/// Registers the shell's tab controller over the app's services.
class ShellBinding extends Bindings {
  @override
  void dependencies() {
    Get.put<ShellNavController>(ShellNavController());
  }
}
