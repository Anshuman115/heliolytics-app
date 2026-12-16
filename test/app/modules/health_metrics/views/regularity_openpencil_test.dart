// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/health_metrics/views/regularity_view.dart';

import '../../../core/support/screen_harness.dart';
import '../health_metrics_test_support.dart';

Widget _screen(RegularityFixture fixture) {
  fixture.put();
  return const RegularityView();
}

void main() {
  screenCaptureTests('health-metrics/regularity', {
    'index': () => _screen(RegularityFixture.index()),
    'irregular': () => _screen(RegularityFixture.irregular()),
    'not-enough-nights': () => _screen(RegularityFixture.notEnoughNights()),
    'loading': () => _screen(RegularityFixture.loading()),
    'failed': () => _screen(RegularityFixture.failed()),
    'offline': () => _screen(RegularityFixture.offline()),
  });
}
