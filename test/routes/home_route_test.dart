// ignore_for_file: deprecated_member_use

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/data/services/storage/check_in_pending_storage.dart';
import 'package:heliolytics/modules/live_glance/controllers/live_glance_controller.dart';
import 'package:heliolytics/modules/shell/bindings/shell_binding.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/modules/you/controllers/you_controller.dart';

import '../modules/live_glance/live_glance_test_support.dart';
import '../support/memory_settings.dart';
import '../support/usage_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(Get.reset);

  test('the shell binding registers the tab, the glance and You', () {
    registerLiveGlanceServices();
    Get.put(CheckInPendingStorage(testSettings));
    Get.put(testUsage());
    ShellBinding().dependencies();

    expect(Get.isRegistered<ShellNavController>(), isTrue);
    expect(Get.isRegistered<LiveGlanceController>(), isTrue);
    expect(Get.isRegistered<YouController>(), isTrue);
    expect(Get.find<ShellNavController>().tab.value, NavTab.today);
  });
}
