// ignore_for_file: deprecated_member_use

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/widgets/components/td_nav.dart';
import 'package:heliolytics/app/modules/live_glance/controllers/live_glance_controller.dart';
import 'package:heliolytics/app/modules/shell/bindings/shell_binding.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/app/modules/you/controllers/you_controller.dart';

import '../modules/live_glance/live_glance_test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(Get.reset);

  test('the shell binding registers the tab, the glance and You', () {
    registerLiveGlanceServices();
    ShellBinding().dependencies();

    expect(Get.isRegistered<ShellNavController>(), isTrue);
    expect(Get.isRegistered<LiveGlanceController>(), isTrue);
    expect(Get.isRegistered<YouController>(), isTrue);
    expect(Get.find<ShellNavController>().tab.value, NavTab.today);
  });
}
