// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/health_metrics/views/vo2_max_view.dart';

import '../../../core/support/screen_harness.dart';
import '../health_metrics_test_support.dart';

Widget _screen(Vo2MaxFixture fixture) {
  fixture.put();
  return const Vo2MaxView();
}

void main() {
  screenCaptureTests('health-metrics/vo2-max', {
    'value': () => _screen(Vo2MaxFixture.value(note: null)),
    'source-sheet': () => _screen(Vo2MaxFixture.sourceSheet()),
    'no-estimate': () => _screen(Vo2MaxFixture.noEstimate()),
    'needs-profile': () => _screen(Vo2MaxFixture.needsProfile()),
    'loading': () => _screen(Vo2MaxFixture.loading()),
    'failed': () => _screen(Vo2MaxFixture.failed()),
    'offline': () => _screen(Vo2MaxFixture.offline()),
  });
}
