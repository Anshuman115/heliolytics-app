// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_modal_layer.dart';
import 'package:heliolytics/core/widgets/components/td_sheet_scope.dart';
import 'package:heliolytics/data/models/edit_workout_request.dart';
import 'package:heliolytics/modules/edit_workout/views/edit_workout_copy.dart';
import 'package:heliolytics/modules/edit_workout/views/edit_workout_sheets.dart';
import 'package:heliolytics/modules/edit_workout/controllers/edit_workout_controller.dart';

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
      final undoing = controller.undoing.value;
      final undoFailed = controller.undoFailed.value;
      final page = Material(
        type: MaterialType.transparency,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (saved)
              Positioned(
                left: TdSize.sp16,
                right: TdSize.sp16,
                bottom: TdSize.sp22,
                // An Undo on its way, or one that failed, keeps the toast up.
                child: undoing || undoFailed
                    ? _toast()
                    : _ClosesAfter(onClose: controller.close, child: _toast()),
              )
            else
              TdRouteModal(
                label: switch (controller.mode) {
                  EditWorkoutMode.trim => EditWorkoutCopy.trimTitle,
                  EditWorkoutMode.add => EditWorkoutCopy.addTitle,
                  EditWorkoutMode.suggested => EditWorkoutCopy.suggestedTitle,
                  EditWorkoutMode.delete =>
                    controller.isLocalDiscard
                        ? EditWorkoutCopy.discardTitle
                        : EditWorkoutCopy.deleteTitle,
                },
                onDismiss: null,
                alignment: controller.mode == EditWorkoutMode.delete
                    ? Alignment.center
                    : Alignment.bottomCenter,
                scrim: colors.ink.withValues(alpha: editWorkoutScrimAlpha),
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
                  EditWorkoutMode.delete => EditWorkoutDeleteDialog(
                    controller: controller,
                  ),
                },
              ),
          ],
        ),
      );
      // Back would close this page under a write that then closes the one
      // beneath it.
      return TdSheetScope(
        open: controller.saving.value || undoing,
        onClose: null,
        child: page,
      );
    });
  }

  Widget _toast() => EditWorkoutSavedToast(
    controller: controller,
    onUndo: () => unawaited(_undoAndClose(controller)),
  );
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
