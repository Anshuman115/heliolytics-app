import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The switcher chips that open their own health page.
const Map<String, String Function(String dayKey)> _pages = {
  'Steps': Routes.steps,
  'Distance': Routes.distance,
  'Floors': Routes.floors,
  'Heart pts': Routes.heartPoints,
  'Active min': Routes.activeMinutes,
  'VO2 max': Routes.vo2Max,
};

/// The switcher chips that open a metric on the Trends tab.
const Map<String, String> _trends = {
  'Calories': 'calories',
  'Load': 'load',
  'Recovery': 'recovery',
  'Sleep': 'sleep',
  'Stress': 'stress',
};

/// Opens the metric a switcher chip names, keeping [dayKey]. A health page
/// replaces the one on screen, so each page reads the day it was opened for.
void openMetric(String label, String dayKey) {
  final page = _pages[label];
  if (page != null) {
    unawaited(Get.offNamed<void>(page(dayKey)));
    return;
  }
  unawaited(
    Get.find<ShellNavController>().open(
      NavTab.trends,
      metric: _trends[label]!,
      dayKey: dayKey,
    ),
  );
}
