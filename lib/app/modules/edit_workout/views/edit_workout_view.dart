// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/edit_workout_request.dart';
import 'package:heliolytics/app/modules/edit_workout/views/edit_workout_sheets.dart';
import 'package:heliolytics/app/modules/edit_workout/controllers/edit_workout_controller.dart';

/// Workouts › Edit workout: the trim, add, suggested, delete confirm and
/// saved toast OpenPencil draws over the page it was opened from.
///
/// The route is not opaque, so this page paints no background of its own and
/// keeps no safe area; the page beneath supplies both.
class EditWorkoutView extends GetView<EditWorkoutController> {
  const EditWorkoutView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      final colors = context.td;
      final saved = state == EditWorkoutPageState.saved;
      return Material(
        type: MaterialType.transparency,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (!saved)
              ColoredBox(
                color: colors.ink.withValues(alpha: editWorkoutScrimAlpha),
              ),
            if (saved)
              Positioned(
                left: TdSize.sp16,
                right: TdSize.sp16,
                bottom: TdSize.sp22,
                child: _ClosesAfter(
                  onClose: controller.close,
                  child: EditWorkoutSavedToast(
                    controller: controller,
                    onUndo: () => unawaited(_undoAndClose(controller)),
                  ),
                ),
              )
            else if (controller.mode == EditWorkoutMode.delete)
              Center(child: EditWorkoutDeleteDialog(controller: controller))
            else
              Align(
                alignment: Alignment.bottomCenter,
                child: switch (controller.mode) {
                  EditWorkoutMode.trim => EditWorkoutTrimSheet(
                    controller: controller,
                  ),
                  EditWorkoutMode.add => EditWorkoutAddSheet(
                    controller: controller,
                  ),
                  EditWorkoutMode.suggested => EditWorkoutSuggestedSheet(
                    controller: controller,
                  ),
                  EditWorkoutMode.delete => const SizedBox.shrink(),
                },
              ),
          ],
        ),
      );
    });
  }
}

Future<void> _undoAndClose(EditWorkoutController controller) async {
  if (await controller.undo()) controller.close();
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
