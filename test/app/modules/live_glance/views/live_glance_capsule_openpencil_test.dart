// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/modules/live_glance/controllers/live_glance_controller.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';
import 'package:heliolytics/app/modules/you/views/you_view.dart';

import '../../../core/support/screen_harness.dart';
import '../../trends/views/trends_metric_fixtures.dart';
import '../../you/you_test_support.dart';
import '../live_glance_test_support.dart';

/// Puts the shell nav the tab pages read and the live glance the capsule
/// reads. The controller reads its state from the recording, so the frame
/// needs no ticker; `load` only fills the goal bar.
void _mount(LiveGlanceFixture fixture) {
  if (!Get.isRegistered<ShellNavController>()) {
    Get.put<ShellNavController>(ShellNavController());
  }
  Get.put<LiveGlanceController>(fixture.controller);
  unawaited(fixture.controller.load());
}

LiveGlanceFixture _glance({
  WorkoutSessionState state = WorkoutSessionState.recording,
  bool asksStill = false,
  List<WorkoutPause> pauses = const <WorkoutPause>[],
}) {
  final clock = GlanceClock(DateTime.utc(2026, 12, 11, 8, 0));
  return LiveGlanceFixture.create(
    asksStill: asksStill,
    clock: clock,
    recording: glanceRecording(clock: clock, state: state, pauses: pauses),
  );
}

void main() {
  screenCaptureTests('workouts/live-glance', {
    // OpenPencil 00 is the Temp month row above a recording capsule.
    '00-capsule-above-tab-bar': () {
      _mount(_glance());
      metricControllerSync(
        metric: TrendsMetric.temp,
        period: TrendPeriod.month,
      );
      return const TrendsView();
    },
    // OpenPencil 03 is the You page above a paused capsule.
    '03-capsule-paused': () {
      _mount(
        _glance(
          state: WorkoutSessionState.paused,
          pauses: [
            WorkoutPause(startedAt: DateTime.utc(2026, 12, 11, 7, 58, 36)),
          ],
        ),
      );
      YouFixture.loaded(syncedAgo: const Duration(minutes: 12)).put();
      return const YouView();
    },
    // OpenPencil 04 is the Temp day row above the still question.
    '04-capsule-stop-question': () {
      _mount(_glance(asksStill: true));
      metricControllerSync(metric: TrendsMetric.temp, period: TrendPeriod.day);
      return const TrendsView();
    },
  });
}
