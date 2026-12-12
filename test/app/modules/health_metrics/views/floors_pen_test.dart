// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/health_metrics/views/floors_view.dart';

import '../../../core/support/screen_harness.dart';
import '../health_metrics_test_support.dart';

Widget _screen(FloorsFixture fixture) {
  fixture.put();
  return const FloorsView();
}

void main() {
  screenCaptureTests('health-metrics/floors', {
    'loaded': () => _screen(FloorsFixture.loaded()),
    'flat-day': () => _screen(FloorsFixture.flatDay()),
    'never-counted': () => _screen(FloorsFixture.neverCounted()),
    'loading': () => _screen(FloorsFixture.loading()),
    'failed': () => _screen(FloorsFixture.failed()),
  });
}
