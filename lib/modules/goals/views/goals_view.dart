import 'dart:async';

// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/goals/controllers/goals_controller.dart';
import 'package:heliolytics/modules/goals/views/goals_copy.dart';
import 'package:heliolytics/modules/goals/views/goals_sheet.dart';

/// You & settings › Goals: the ink scrim and the goal sheet, drawn over the
/// page the route was opened from. The saved state keeps the toast only.
class GoalsView extends GetView<GoalsController> {
  const GoalsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      final off =
          state == GoalsPageState.outOfRange ||
          state == GoalsPageState.saveFailed;
      final saving = controller.saving.value;
      // A see-through route has no Scaffold: the Material gives its text the
      // theme's style instead of the debug underline.
      // While a save runs, back and the scrim keep the sheet up.
      return TdSheetScope(
        open: saving,
        onClose: null,
        child: Material(
        type: MaterialType.transparency,
        child: DayTone(
          state: off ? TdDayState.off : TdDayState.on,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (state == GoalsPageState.saved)
                _toast()
              else ...[
                Positioned.fill(
                  child: GestureDetector(
                    excludeFromSemantics: true,
                    behavior: HitTestBehavior.opaque,
                    onTap: saving ? null : _cancel,
                    child: ColoredBox(
                      color: context.td.ink.withValues(alpha: 0.45),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: SafeArea(
                    top: false,
                    child: GoalsSheet(
                      controller: controller,
                      onCancel: saving ? null : _cancel,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        ),
      );
    });
  }

  Widget _toast() {
    return Positioned(
      left: TdSize.sp16,
      right: TdSize.sp16,
      bottom: TdSize.sp16 + 54 + TdSize.sp12,
      child: _ClosesAfter(
        onClose: _cancel,
        child: TdTap(
          onTap: _cancel,
          child: const TdToast(
            icon: TdIcons.check,
            label: GoalsCopy.savedToast,
          ),
        ),
      ),
    );
  }

  void _cancel() => Get.back<void>();
}

/// Closes the route a moment after the saved toast shows: the route sits on
/// top of the page, so while it stays the page below takes no taps.
class _ClosesAfter extends StatefulWidget {
  const _ClosesAfter({required this.onClose, required this.child});

  static const Duration delay = Duration(seconds: 2);

  final VoidCallback onClose;
  final Widget child;

  @override
  State<_ClosesAfter> createState() => _ClosesAfterState();
}

class _ClosesAfterState extends State<_ClosesAfter> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(_ClosesAfter.delay, widget.onClose);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
