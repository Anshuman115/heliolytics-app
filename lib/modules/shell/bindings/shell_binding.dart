import 'package:get/get.dart';

import 'package:heliolytics/data/services/app/usage_service.dart';
import 'package:heliolytics/modules/ask/bindings/ask_binding.dart';
import 'package:heliolytics/modules/live_glance/bindings/live_glance_binding.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/modules/today/bindings/today_binding.dart';
import 'package:heliolytics/modules/you/bindings/you_binding.dart';

/// The shell owns the live workout and the tab factories for this route.
class ShellBinding extends Bindings {
  @override
  void dependencies() {
    final nav = Get.put(
      ShellNavController(
        onTab: (tab) => Get.find<UsageService>().openTab(tab.name),
      ),
    );
    LiveGlanceBinding().dependencies();
    TodayBinding().dependencies();
    nav.trends.dependencies();
    AskBinding().dependencies();
    YouBinding().dependencies();
  }
}
