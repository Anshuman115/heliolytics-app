// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_modal_layer.dart';
import 'package:heliolytics/core/widgets/components/td_sheet_scope.dart';
import 'package:heliolytics/core/widgets/td_screen.dart';
import 'package:heliolytics/data/models/habit_age_week.dart';
import 'package:heliolytics/modules/health_metrics/controllers/habit_age_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/habit_age_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/habit_age_info_sheet.dart';
import 'package:heliolytics/modules/health_metrics/views/habit_age_parts.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Health metrics › Habit Age: the Sunday estimate, its pace, the six habits
/// behind it, or why it is withheld.
class HabitAgeView extends GetView<HabitAgeController> {
  const HabitAgeView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      return TdSheetScope(
        open: controller.infoOpen.value,
        onClose: controller.closeInfo,
        child: Stack(
          children: [
            TdScreen(
              top: Padding(
                padding: const EdgeInsets.only(top: TdSize.sp18),
                child: HabitAgeBackBar(onInfo: controller.openInfo),
              ),
              padding: const EdgeInsets.fromLTRB(
                TdSize.sp16,
                TdSize.sp10,
                TdSize.sp16,
                TdSize.sp16,
              ),
              child: _page(state),
            ),
            TdModalLayer(
              label: HabitAgeCopy.title,
              onDismiss: controller.closeInfo,
              child: controller.infoOpen.value
                  ? HabitAgeInfoSheet(onClose: controller.closeInfo)
                  : null,
            ),
          ],
        ),
      );
    });
  }

  Widget _page(HabitAgePageState state) => switch (state) {
    HabitAgePageState.loading => const HabitAgeLoading(),
    HabitAgePageState.failed => HabitAgeFailed(onRetry: controller.retry),
    HabitAgePageState.offline => HabitAgeOffline(
      controller: controller,
      onRetry: controller.retry,
      child: controller.habitAge.value?.withheld == null
          ? HabitAgeEstimate(controller: controller, offline: true)
          : _withheld(),
    ),
    HabitAgePageState.withheld => _withheld(),
    HabitAgePageState.estimate => HabitAgeEstimate(controller: controller),
  };

  Widget _withheld() =>
      controller.habitAge.value?.withheld?.reason ==
          HabitAgeWithheldReason.building
      ? HabitAgeBuilding(controller: controller)
      : HabitAgeWithheldEstimate(
          controller: controller,
          onAction:
              controller.habitAge.value?.withheld?.reason ==
                  HabitAgeWithheldReason.preparing
              ? controller.retry
              : _openProfile,
        );

  /// Reads the page again once the profile page closes.
  Future<void> _openProfile() async {
    await Get.toNamed<void>(Routes.profileEdit);
    await controller.load();
  }
}
