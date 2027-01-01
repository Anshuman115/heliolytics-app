import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/ask/controllers/ask_controller.dart';
import 'package:heliolytics/modules/today/bindings/today_binding.dart';
import 'package:heliolytics/modules/journal/controllers/journal_day_controller.dart';
import 'package:heliolytics/modules/today/controllers/check_in_controller.dart';
import 'package:heliolytics/modules/today/controllers/today_briefs_controller.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/modules/trends/bindings/trends_binding.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/modules/you/controllers/you_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The shell's selected tab and the way a screen hands a link to a tab.
///
/// The shell's tabs are Today, Trends, Ask and You.
class ShellNavController extends GetxController {
  ShellNavController({this.onTab});

  /// Told the tab on show, at the start and on every change.
  final void Function(NavTab tab)? onTab;

  final trends = TrendsBinding();

  /// The selected bottom-nav tab.
  final tab = NavTab.today.obs;

  @override
  void onInit() {
    super.onInit();
    final onTab = this.onTab;
    if (onTab == null) return;
    onTab(tab.value);
    ever(tab, onTab);
  }

  /// Selects [next] on the tab in place, for a tap on the nav.
  void go(NavTab next) {
    tab.value = next;
    _retryFailed(next);
  }

  /// Reads again what [next] could not read last time. The tabs stay built
  /// between visits, so without this a failed card outlives the failure.
  void _retryFailed(NavTab next) {
    switch (next) {
      case NavTab.today:
        final today = _built<TodayController>(tag: TodayBinding.tag);
        if (today != null) unawaited(today.retryFailed());
        _built<CheckInController>()?.retryLoad();
        _built<TodayBriefsController>()?.refreshOnVisit();
        _built<JournalDayController>()?.retryLoad();
      case NavTab.trends:
        _built<TrendsController>(tag: TrendsBinding.tag)?.retryFailed();
      case NavTab.ask:
        _built<AskController>()?.retryFailed();
      case NavTab.you:
        final you = _built<YouController>();
        if (you != null) unawaited(you.retryFailed());
    }
  }

  /// The controller when its page has been open, or null: finding a lazy one
  /// would create it and load a page nobody opened.
  T? _built<T>({String? tag}) =>
      Get.isRegistered<T>(tag: tag) && !Get.isPrepared<T>(tag: tag)
      ? Get.find<T>(tag: tag)
      : null;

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

  /// Returns to the shell, selects [next], and reads what the link names: the
  /// day for Today, and the metric, day and period for Trends.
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
    final linked = metric != null || dayKey != null || period != null;
    if (next == NavTab.today && dayKey != null) {
      go(next);
      return Get.find<TodayController>(tag: TodayBinding.tag).selectDay(dayKey);
    }
    if (next != NavTab.trends || !linked) return go(next);
    tab.value = next;
    await trends.open(metric: metric, dayKey: dayKey, period: period);
  }
}
