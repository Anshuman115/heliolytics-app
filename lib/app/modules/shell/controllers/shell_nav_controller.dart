import 'package:get/get.dart';

import 'package:heliolytics/app/core/widgets/components/td_nav.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The shell's selected tab and the way a screen hands a link to a tab.
///
/// The shell's tabs are the three OpenPencil destinations: Today, Trends and You.
class ShellNavController extends GetxController {
  /// The tag the Trends tab keeps its controller under, so a link reaches the
  /// tab's own selection rather than a second controller.
  static const String trendsTag = 'trends-tab';

  /// The selected bottom-nav tab.
  final tab = NavTab.today.obs;

  /// Selects [next] on the tab in place, for a tap on the nav.
  void go(NavTab next) => tab.value = next;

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
    await Get.find<TrendsController>(
      tag: trendsTag,
    ).openLink(metricId: metric, dayKey: dayKey, requestedPeriod: period);
  }
}
