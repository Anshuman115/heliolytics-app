// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/modules/today/bindings/today_binding.dart';
import 'package:heliolytics/app/modules/today/controllers/check_in_controller.dart';
import 'package:heliolytics/app/modules/today/controllers/strap_alert_controller.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/controllers/your_week_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_view.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The Today page as the shell's home tab shows it.
///
/// The tab keeps its own tagged controller so a Today page opened later never
/// picks it up.
class TodayTabView extends StatefulWidget {
  const TodayTabView({super.key, this.onOpenSettings, this.onOpenActivity});

  /// The shell's way into Cloud API settings: the You tab.
  final VoidCallback? onOpenSettings;

  /// The way to start a workout from an empty day: the sport chooser.
  final VoidCallback? onOpenActivity;

  @override
  State<TodayTabView> createState() => _TodayTabViewState();
}

class _TodayTabViewState extends State<TodayTabView> {
  static const String _tag = 'today-tab';

  final TodayController _controller = TodayBinding.create();

  /// Keeps the strap alert row on the day the tab shows.
  Worker? _alertDay;

  @override
  void initState() {
    super.initState();
    Get.put<TodayController>(_controller, tag: _tag);
    if (!Get.isRegistered<CheckInController>()) {
      Get.put<CheckInController>(TodayBinding.createCheckIn());
    }
    if (!Get.isRegistered<StrapAlertController>()) {
      Get.put<StrapAlertController>(TodayBinding.createStrapAlert());
    }
    if (!Get.isRegistered<YourWeekController>()) {
      Get.put<YourWeekController>(TodayBinding.createYourWeek());
    }
    _alertDay = ever<String>(
      _controller.selectedDayKey,
      (day) => Get.find<StrapAlertController>().selectDay(day),
    );
  }

  @override
  void dispose() {
    _alertDay?.dispose();
    Get.delete<TodayController>(tag: _tag, force: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TodayView(
    tag: _tag,
    onOpenSettings: widget.onOpenSettings,
    onOpenActivity: widget.onOpenActivity,
    onEdit: () => Get.toNamed<void>(
      Routes.editToday,
      parameters: {Routes.dayKeyParam: _controller.displayedDayKey},
    ),
  );
}
