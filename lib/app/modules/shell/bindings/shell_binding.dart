import 'package:get/get.dart';

import 'package:heliolytics/app/modules/live_glance/bindings/live_glance_binding.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/app/modules/you/bindings/you_binding.dart';

/// Registers the shell's tab controller, the live glance every tab reads, and
/// the You tab's controller over the services from main.dart.
class ShellBinding extends Bindings {
  @override
  void dependencies() {
    Get.put<ShellNavController>(ShellNavController());
    LiveGlanceBinding().dependencies();
    YouBinding().dependencies();
  }
}
