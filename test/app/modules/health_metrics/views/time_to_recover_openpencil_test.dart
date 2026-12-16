// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/health_metrics/views/time_to_recover_view.dart';

import '../../../core/support/screen_harness.dart';
import '../health_metrics_test_support.dart';

Widget _screen(RecoveryFixture fixture, {bool openWorkouts = false}) {
  final controller = fixture.put();
  if (openWorkouts) controller.toggleWorkouts();
  return const TimeToRecoverView();
}

void main() {
  screenCaptureTests('health-metrics/time-to-recover', {
    '00-hours-left': () => _screen(RecoveryFixture.hoursLeft()),
    '01-recovered': () => _screen(RecoveryFixture.recovered()),
    '02-per-workout': () =>
        _screen(RecoveryFixture.hoursLeft(), openWorkouts: true),
    '03-no-workout': () => _screen(RecoveryFixture.noWorkout()),
    '04-loading': () => _screen(RecoveryFixture.loading()),
    '05-failed': () => _screen(RecoveryFixture.failed()),
    '06-offline': () => _screen(RecoveryFixture.offline()),
  });
}
