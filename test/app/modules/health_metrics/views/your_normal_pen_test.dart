// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/health_metrics/views/your_normal_view.dart';

import '../../../core/support/screen_harness.dart';
import '../health_metrics_test_support.dart';

Widget _screen(YourNormalFixture fixture) {
  fixture.put();
  return const YourNormalView();
}

void main() {
  screenCaptureTests('health-metrics/your-normal', {
    'ranges': () => _screen(YourNormalFixture.ranges()),
    'building-baseline': () => _screen(YourNormalFixture.buildingBaseline()),
    'range-expanded': () => _screen(YourNormalFixture.rangeExpanded()),
    'loading': () => _screen(YourNormalFixture.loading()),
    'failed': () => _screen(YourNormalFixture.failed()),
    'offline': () => _screen(YourNormalFixture.offline()),
  });
}
