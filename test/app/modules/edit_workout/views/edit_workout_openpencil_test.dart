// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/edit_workout_request.dart';
import 'package:heliolytics/app/modules/edit_workout/views/edit_workout_view.dart';
import 'package:heliolytics/app/modules/workouts/views/workout_summary_view.dart';

import '../../../core/support/screen_harness.dart';
import '../../workouts/support/workout_summary_fixture.dart';
import '../../workouts/views/workout_summary_scenes.dart';
import '../edit_workout_test_support.dart';

/// The frames draw the summary page under the delete route's scrim.
const Widget _sheets = Stack(
  fit: StackFit.expand,
  children: [WorkoutSummaryView(), EditWorkoutView()],
);

Widget _cloudDelete() {
  WorkoutSummaryScene.run().put();
  final fixture = EditWorkoutFixture()..setUp();
  Get.put(
    fixture.controller(
      EditWorkoutRequest.delete(
        id: workoutSummaryId,
        dayKey: workoutSummaryDayKey,
      ),
    ),
  );
  return _sheets;
}

Widget _localDiscard() {
  final scene = WorkoutSummaryScene.notSaved();
  scene.put();
  final clientId = scene.harness.recorder?.recording.value?.clientId;
  final fixture = EditWorkoutFixture()..setUp();
  Get.put(
    fixture.controller(
      EditWorkoutRequest.delete(
        localClientId: clientId ?? 'capture_local',
        dayKey: workoutSummaryDayKey,
      ),
    ),
  );
  return _sheets;
}

Widget _deletedUndo() {
  final controller = WorkoutSummaryScene.noHeartRate().put();
  controller.deletedToast.value = true;
  return const WorkoutSummaryView();
}

Widget _restoreFailed() {
  final controller = WorkoutSummaryScene.noHeartRate().put();
  controller.restoreFailed.value = true;
  return const WorkoutSummaryView();
}

void main() {
  screenCaptureTests('workouts/edit-workout', {
    '08-cloud-delete': _cloudDelete,
    '09-discard-phone-copy': _localDiscard,
    '10-deleted-with-undo': _deletedUndo,
    '11-restore-failed': _restoreFailed,
  });
}
