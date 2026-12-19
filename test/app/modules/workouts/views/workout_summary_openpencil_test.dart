// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/workouts/views/workout_summary_view.dart';

import '../../../core/support/screen_harness.dart';
import 'workout_summary_scenes.dart';

Widget _screen(WorkoutSummaryScene scene) {
  scene.put();
  return const WorkoutSummaryView();
}

void main() {
  screenCaptureTests('workouts/summary', {
    '00-run': () => _screen(WorkoutSummaryScene.run()),
    '01-strength': () => _screen(WorkoutSummaryScene.strength()),
    '02-hiit-rounds': () => _screen(WorkoutSummaryScene.hiit()),
    '03-mind': () => _screen(WorkoutSummaryScene.mind()),
    '04-no-hr-readings': () => _screen(WorkoutSummaryScene.noHeartRate()),
    '05-time-to-recover': () => _screen(WorkoutSummaryScene.recover()),
    '06-loading': () => _screen(WorkoutSummaryScene.loading()),
    '07-failed': () => _screen(WorkoutSummaryScene.failed()),
    '08-offline': () => _screen(WorkoutSummaryScene.offline()),
    '09-load-info': () => _screen(WorkoutSummaryScene.loadInfo()),
    '12-phone-copy': () => _screen(WorkoutSummaryScene.notSaved()),
  });
  screenCaptureTests(
    'workouts/summary',
    {
      '11-manual-without-heart-rate': () =>
          _screen(WorkoutSummaryScene.manualNoHeartRate()),
    },
    dayState: TdDayState.off,
  );
}
