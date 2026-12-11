// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/health_metrics/views/night_vitals_view.dart';

import '../../../core/support/screen_harness.dart';
import '../health_metrics_test_support.dart';

Widget _screen(NightVitalsFixture fixture) {
  fixture.put();
  return const NightVitalsView();
}

void main() {
  screenCaptureTests('health-metrics/night-vitals', {
    '00-lines-over-the-night': () =>
        _screen(NightVitalsFixture.lines(note: 'settled early')),
    '01-no-night-hr': () =>
        _screen(NightVitalsFixture.noNightHr(note: 'strap was off')),
    '02-loading': () => _screen(NightVitalsFixture.loading()),
    '03-failed': () => _screen(NightVitalsFixture.failed()),
    '04-offline': () => _screen(NightVitalsFixture.offline()),
  });
}
