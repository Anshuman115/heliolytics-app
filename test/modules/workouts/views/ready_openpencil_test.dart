// ignore_for_file: deprecated_member_use

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/models/workout_setup.dart';
import 'package:heliolytics/modules/workouts/views/ready_view.dart';

import '../../../core/support/screen_harness.dart';
import '../workouts_ready_support.dart';

void main() {
  setUpAll(registerReadyFallbacks);
  // The older Ready frames draw goals and plans the app no longer has.
  screenCaptureTests('workouts/ready', {
    '23-free': () {
      ReadyScreenFixture.free().put();
      return const ReadyView();
    },
    '24-buzz-above-off': () {
      ReadyScreenFixture.run().put();
      return const ReadyView();
    },
    '25-buzz-above-160-bpm': () {
      ReadyScreenFixture.run(
        setup: const WorkoutSetup(outdoor: true, buzzAbove: 160),
      ).put();
      return const ReadyView();
    },
    '26-buzz-above-picker': () {
      ReadyScreenFixture.run().put();
      return const ReadyView();
    },
  }, beforeCapture: _openBuzzSheet);
}

Future<void> _openBuzzSheet(WidgetTester tester, String stem) async {
  if (!stem.contains('26-buzz-above-picker')) return;
  await tester.tap(find.text('Buzz above'));
  await tester.pumpAndSettle();
}
