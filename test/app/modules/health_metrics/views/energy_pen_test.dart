// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/health_metrics/views/energy_view.dart';

import '../../../core/support/screen_harness.dart';
import '../health_metrics_test_support.dart';

Widget _screen(EnergyFixture fixture) {
  fixture.put();
  return const EnergyView();
}

void main() {
  screenCaptureTests('health-metrics/energy', {
    'day-curve': () => _screen(EnergyFixture.dayCurve()),
    'low': () => _screen(EnergyFixture.low()),
    'breakdown': () => _screen(EnergyFixture.breakdown()),
    'not-enough-data': () => _screen(EnergyFixture.firstNight()),
    'loading': () => _screen(EnergyFixture.loading()),
    'failed': () => _screen(EnergyFixture.failed()),
    'offline': () => _screen(EnergyFixture.offline()),
  });
}
