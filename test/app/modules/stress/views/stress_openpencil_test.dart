// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/stress/views/stress_view.dart';

import '../../../core/support/screen_harness.dart';
import '../stress_test_support.dart';

Widget _screen(StressFixture fixture) {
  fixture.put();
  return const StressView();
}

void main() {
  screenCaptureTests('day-details/stress', {
    'calm': () => _screen(StressFixture.calm()),
    'high': () => _screen(StressFixture.high()),
    'medium': () => _screen(StressFixture.medium()),
    'no-sleep-stress': () => _screen(StressFixture.noSleepStress()),
    'one-sample': () => _screen(StressFixture.oneSample()),
    'info-sheet': () => _screen(StressFixture.calm(infoOpen: true)),
    'loading': () => _screen(StressFixture.loading()),
    'error': () => _screen(StressFixture.failed()),
    'no-data': () => _screen(StressFixture.noData()),
  });
}
