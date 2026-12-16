// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/health_metrics/views/distance_view.dart';

import '../../../core/support/screen_harness.dart';
import '../health_metrics_test_support.dart';

Widget _screen(DistanceFixture fixture) {
  fixture.put();
  return const DistanceView();
}

void main() {
  screenCaptureTests('health-metrics/distance', {
    'day-total': () => _screen(DistanceFixture.openPencilDayTotal()),
    'from-route': () => _screen(DistanceFixture.openPencilFromRoute()),
    'estimated-from-steps': () => _screen(DistanceFixture.openPencilEstimated()),
    'loading': () => _screen(DistanceFixture.loading()),
    'failed': () => _screen(DistanceFixture.failed()),
    'offline': () => _screen(DistanceFixture.offline()),
  });
}
