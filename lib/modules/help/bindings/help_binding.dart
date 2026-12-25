import 'package:get/get.dart';

import 'package:heliolytics/modules/help/controllers/help_controller.dart';

/// Registers the Help controller.
class HelpBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<HelpController>(HelpController.new);
  }
}
