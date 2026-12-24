// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/workouts/controllers/workout_summary_controller.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_bar.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_cards.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_copy.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_sheet.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_states.dart';

/// Workouts › Workout summary: one workout's recorded detail.
class WorkoutSummaryView extends GetView<WorkoutSummaryController> {
  const WorkoutSummaryView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state;
      // Reading the note here keeps the handwritten line tracked when the
      // day notes answer after the detail.
      final note = controller.note;
      final workoutNote = controller.workoutNote;
      // The sheets sit outside TdScreen's Scaffold: the Material gives their text the theme's style instead of the debug underline.
      final page = Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            TdScreen(
              bottom: _bottom(state),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp10,
                children: [
                  WorkoutSummaryBar(
                    title: _title(state, finished: controller.justFinished),
                    onBack: _back,
                    onEdit: controller.openEdit,
                    showEdit:
                        state == WorkoutSummaryState.run ||
                        state == WorkoutSummaryState.hiitRounds ||
                        state == WorkoutSummaryState.strength ||
                        state == WorkoutSummaryState.mind ||
                        state == WorkoutSummaryState.noHrReadings,
                  ),
                  if (state == WorkoutSummaryState.loading)
                    const WorkoutSummaryLoading()
                  else if (state == WorkoutSummaryState.failed)
                    WorkoutSummaryFailed(controller: controller)
                  else
                    WorkoutSummaryContent(
                      controller: controller,
                      state: state,
                      note: note,
                      workoutNote: workoutNote,
                    ),
                ],
              ),
            ),
            if (state == WorkoutSummaryState.loadInfo)
              WorkoutLoadInfoSheet(onClose: controller.closeLoadInfo),
            if (controller.deletedToast.value)
              Positioned(
                left: TdSize.sp16,
                right: TdSize.sp16,
                bottom: TdSize.sp22,
                child: TdToast(
                  icon: TdIcons.check,
                  label: WorkoutSummaryCopy.deletedToast,
                  action: controller.canUndoDelete
                      ? TdPill(
                          label: WorkoutSummaryCopy.undo,
                          fillColor: context.td.bg,
                          labelColor: context.td.ink,
                          onTap: () => unawaited(controller.undoDelete()),
                        )
                      : null,
                ),
              ),
            if (controller.restoreFailed.value)
              Positioned(
                left: TdSize.sp16,
                right: TdSize.sp16,
                bottom: TdSize.sp22,
                child: TdToast(
                  label: WorkoutSummaryCopy.restoreFailed,
                  action: TdPill(
                    label: WorkoutSummaryCopy.close,
                    fillColor: context.td.bg,
                    labelColor: context.td.ink,
                    onTap: controller.closeRestoreFailure,
                  ),
                ),
              ),
          ],
        ),
      );
      return TdSheetScope(
        open: state == WorkoutSummaryState.loadInfo,
        onClose: controller.closeLoadInfo,
        child: page,
      );
    });
  }

  void _back() => Get.back();

  static String _title(
    WorkoutSummaryState state, {
    required bool finished,
  }) => switch (state) {
    _ when !finished => WorkoutSummaryCopy.title,
    WorkoutSummaryState.run ||
    WorkoutSummaryState.hiitRounds ||
    WorkoutSummaryState.offline ||
    WorkoutSummaryState.saving ||
    WorkoutSummaryState.notSaved ||
    WorkoutSummaryState.loadInfo => WorkoutSummaryCopy.titleDone,
    _ => WorkoutSummaryCopy.title,
  };

  /// The actions OpenPencil pins under the scroll: Done right after finishing, and
  /// Delete on every frame that carries a workout.
  Widget? _bottom(WorkoutSummaryState state) {
    final delete = TdButton(
      label: state == WorkoutSummaryState.notSaved
          ? WorkoutSummaryCopy.discardCopy
          : WorkoutSummaryCopy.deleteWorkout,
      icon: TdIcons.trash2,
      kind: ButtonKind.secondary,
      onPressed: controller.canDelete ? controller.openDelete : null,
    );
    return switch (state) {
      WorkoutSummaryState.run ||
      WorkoutSummaryState.hiitRounds ||
        WorkoutSummaryState.offline ||
      WorkoutSummaryState.saving ||
      WorkoutSummaryState.notSaved when controller.justFinished => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          TdButton(
            label: WorkoutSummaryCopy.done,
            icon: TdIcons.check,
            onPressed: _back,
          ),
          delete,
        ],
      ),
      WorkoutSummaryState.run ||
      WorkoutSummaryState.hiitRounds ||
      WorkoutSummaryState.offline ||
      WorkoutSummaryState.saving ||
      WorkoutSummaryState.notSaved ||
      WorkoutSummaryState.strength ||
      WorkoutSummaryState.mind ||
      WorkoutSummaryState.noHrReadings => delete,
      WorkoutSummaryState.loading ||
      WorkoutSummaryState.failed ||
      WorkoutSummaryState.loadInfo => null,
    };
  }
}
