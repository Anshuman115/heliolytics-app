// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/modules/sleep_plan/controllers/sleep_goal_controller.dart';
import 'package:heliolytics/modules/sleep_plan/views/sleep_goal_sheet.dart';

/// Sleep › Sleep goal: the ink scrim and the goal sheet, drawn over the page
/// the route was opened from.
///
/// The route is not opaque, so the page keeps the screen beneath it. A save
/// pops with the saved minutes, so the page can reload and report them.
class SleepGoalView extends GetView<SleepGoalController> {
  const SleepGoalView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state;
      final failed = state == SleepGoalState.saveFailed;
      final saving = controller.saving.value;
      // A see-through route has no Scaffold: the Material gives its text the
      // theme's style instead of the debug underline.
      return PopScope(
        canPop: !saving,
        child: Material(
          type: MaterialType.transparency,
          child: DayTone(
            state: failed ? TdDayState.off : TdDayState.on,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _Scrim(onTap: saving ? null : _cancel),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: SafeArea(
                    top: false,
                    child: SleepGoalSheet(
                      controller: controller,
                      state: state,
                      onCancel: _cancel,
                      onSaved: _saved,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  void _saved(int minutes) => Get.back<int>(result: minutes);

  void _cancel() {
    if (controller.saving.value) return;
    Get.back<void>();
  }
}

class _Scrim extends StatelessWidget {
  const _Scrim({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: GestureDetector(
        excludeFromSemantics: true,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ColoredBox(color: context.td.ink.withValues(alpha: 0.45)),
      ),
    );
  }
}
