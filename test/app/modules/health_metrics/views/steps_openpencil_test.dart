// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/health_metrics/views/steps_view.dart';

import '../../../core/support/screen_harness.dart';
import '../health_metrics_test_support.dart';

Widget _screen(StepsFixture fixture) {
  fixture.put();
  return const StepsView();
}

void main() {
  screenCaptureTests('health-metrics/steps', {
    'hourly-bars': () => _screen(StepsFixture.hourlyBars()),
    'goal-met': () => _screen(StepsFixture.goalMet()),
    'behind-usual': () => _screen(StepsFixture.behindUsual()),
    'no-steps': () => _screen(StepsFixture.noSteps()),
    'loading': () => _screen(StepsFixture.loading()),
    'failed': () => _screen(StepsFixture.failed()),
    'offline': () => _screen(StepsFixture.offline()),
  });
}
