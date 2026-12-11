// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/modules/workouts/views/ready_view.dart';

import '../../../core/support/screen_harness.dart';
import '../workouts_ready_support.dart';

Widget _screen(ReadyScreenFixture fixture) {
  fixture.put();
  return const ReadyView();
}

void main() {
  setUpAll(registerReadyFallbacks);
  screenCaptureTests('workouts/ready', {
    '00-distance-goal': () => _screen(ReadyScreenFixture.distance()),
    '01-time-goal': () => _screen(ReadyScreenFixture.time()),
    '02-heart-rate-zone-goal': () => _screen(ReadyScreenFixture.zone()),
    '03-run-intervals': () => _screen(ReadyScreenFixture.intervals()),
  });
}
