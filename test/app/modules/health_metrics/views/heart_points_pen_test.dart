// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/health_metrics/views/heart_points_view.dart';

import '../../../core/support/screen_harness.dart';
import '../health_metrics_test_support.dart';

Widget _screen(HeartPointsFixture fixture) {
  fixture.put();
  return const HeartPointsView();
}

void main() {
  screenCaptureTests('health-metrics/heart-points', {
    '7-day-total': () => _screen(HeartPointsFixture.sevenDayTotal()),
    'detail': () => _screen(HeartPointsFixture.detail()),
    'none-yet': () => _screen(HeartPointsFixture.noneYet()),
    'loading': () => _screen(HeartPointsFixture.loading()),
    'failed': () => _screen(HeartPointsFixture.failed()),
    'offline': () => _screen(HeartPointsFixture.offline()),
  });
}
