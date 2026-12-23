import 'package:get/get.dart';

import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/trends/bindings/trends_binding.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The shell's selected tab and the way a screen hands a link to a tab.
///
/// The shell's tabs are the three OpenPencil destinations: Today, Trends and You.
class ShellNavController extends GetxController {
  final trends = TrendsBinding();

  /// The selected bottom-nav tab.
  final tab = NavTab.today.obs;

  /// Selects [next] on the tab in place, for a tap on the nav.
  void go(NavTab next) => tab.value = next;

  /// Closes the info sheet the Trends tab draws. False when none is open.
  bool closeTabSheet() {
    if (tab.value != NavTab.trends ||
        !Get.isRegistered<TrendsController>(tag: TrendsBinding.tag)) {
      return false;
    }
    final controller = Get.find<TrendsController>(tag: TrendsBinding.tag);
    if (!controller.infoSheet.value) return false;
    controller.hideInfoSheet();
    return true;
  }

  /// Returns to the shell, selects [next], and for Trends reads the metric and
  /// day the link names.
  ///
  /// Screens that used to push the Trends or You page call this instead, so
  /// the app keeps one of each and the tab's nav stays live.
  Future<void> open(
    NavTab next, {
    String? metric,
    String? dayKey,
    TrendPeriod? period,
  }) async {
    Get.until((route) => route.settings.name == Routes.home);
    tab.value = next;
    if (next != NavTab.trends) return;
    await trends.open(metric: metric, dayKey: dayKey, period: period);
  }
}
