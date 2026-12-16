// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/health_metrics/views/breathing_view.dart';

import '../../../core/support/screen_harness.dart';
import '../health_metrics_test_support.dart';

Widget _screen(BreathingFixture fixture) {
  fixture.put();
  return const BreathingView();
}

void main() {
  screenCaptureTests('health-metrics/breathing-disturbances', {
    '00-in-band': () => _screen(BreathingFixture.inBand()),
    '01-above-band': () => _screen(BreathingFixture.aboveBand()),
    '02-no-data': () => _screen(BreathingFixture.noData()),
    '03-info-sheet': () {
      final controller = BreathingFixture.inBand().put();
      controller.openInfo();
      return const BreathingView();
    },
    '04-loading': () => _screen(BreathingFixture.loading()),
    '05-failed': () => _screen(BreathingFixture.failedOffline()),
    '06-offline': () => _screen(BreathingFixture.offline()),
  });
}
