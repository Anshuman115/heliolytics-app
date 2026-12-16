// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/goals.dart';

import 'package:heliolytics/app/modules/sleep_plan/views/sleep_goal_view.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/sleep_plan_view.dart';

import '../../../core/support/screen_harness.dart';
import 'sleep_goal_view_support.dart';
import 'sleep_plan_view_support.dart';

/// OpenPencil's sheet frames: the goal sheet over the plan page it opened from.
Widget _sheet(SleepGoalFixture fixture) {
  SleepPlanFixture.set().put();
  fixture.put();
  return const Stack(
    fit: StackFit.expand,
    children: [SleepPlanView(), SleepGoalView()],
  );
}

/// OpenPencil's saved frame is the plan page reporting the goal it just stored.
Widget _plan() {
  SleepPlanFixture.goalSaved().put();
  return const SleepPlanView();
}

void main() {
  setUpAll(() {
    registerFallbackValue(
      const GoalTargets(
        steps: 1000,
        sleepMin: 300,
        activeHours: 1,
        workoutsPerWeek: 1,
        activeKcal: 100,
      ),
    );
    registerFallbackValue(<GoalKind, int>{});
  });
  screenCaptureTests('sleep/sleep-goal', {
    '00-wheels': () => _sheet(SleepGoalFixture.wheels()),
    '01-need-from-age': () => _sheet(SleepGoalFixture.needFromAge()),
    '02-saved': _plan,
    '03-save-failed': () => _sheet(SleepGoalFixture.failed()),
    '04-offline': () => _sheet(SleepGoalFixture.offline()),
    '05-load-failed': () => _sheet(SleepGoalFixture.loadFailed()),
  });
}
