// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/health_metrics/views/active_minutes_view.dart';

import '../../../core/support/screen_harness.dart';
import '../health_metrics_test_support.dart';

Widget _screen(ActiveMinutesFixture fixture) {
  fixture.put();
  return const ActiveMinutesView();
}

void main() {
  screenCaptureTests('health-metrics/active-minutes', {
    'week-vs-150': () => _screen(ActiveMinutesFixture.weekVs150()),
    'aim-met': () => _screen(ActiveMinutesFixture.aimMet()),
    'day-detail': () => _screen(ActiveMinutesFixture.dayDetail()),
    'loading': () => _screen(ActiveMinutesFixture.loading()),
    'failed': () => _screen(ActiveMinutesFixture.failed()),
    'offline': () => _screen(ActiveMinutesFixture.offline()),
  });
}
