// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/health_metrics/views/on_your_feet_view.dart';

import '../../../core/support/screen_harness.dart';
import '../health_metrics_test_support.dart';

Widget _screen(OnYourFeetFixture fixture) {
  fixture.put();
  return const OnYourFeetView();
}

void main() {
  screenCaptureTests('health-metrics/on-your-feet', {
    'loaded': () => _screen(OnYourFeetFixture.loaded()),
    'long-sitting-day': () => _screen(OnYourFeetFixture.longSittingDay()),
    'strap-off': () => _screen(OnYourFeetFixture.strapOff()),
    'no-data': () => _screen(OnYourFeetFixture.noData()),
    'loading': () => _screen(OnYourFeetFixture.loading()),
    'failed': () => _screen(OnYourFeetFixture.failed()),
  });
}
