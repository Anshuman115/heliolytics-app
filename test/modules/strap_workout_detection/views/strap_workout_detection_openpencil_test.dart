// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/data/services/strap/workout/strap_detection_service.dart';
import 'package:heliolytics/modules/strap_workout_detection/views/strap_workout_detection_view.dart';

import '../../../core/support/screen_harness.dart';
import '../strap_workout_detection_test_support.dart';

Widget _screen(DetectionFixture fixture) {
  fixture.put();
  return const StrapWorkoutDetectionView();
}

void main() {
  screenCaptureTests('strap/workout-detection', {
    '00-on': () => _screen(
      DetectionFixture(
        enabled: true,
        sensitivity: StrapDetectionSensitivity.standard,
      ),
    ),
    '01-off': () => _screen(DetectionFixture(enabled: false)),
    '02-not-set-yet': () => _screen(DetectionFixture()),
  });
}
