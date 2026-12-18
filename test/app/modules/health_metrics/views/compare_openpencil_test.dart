// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/compare_series.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/compare_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/compare_view.dart';

import '../../../core/support/screen_harness.dart';
import '../health_metrics_test_support.dart';

Widget _screen(CompareFixture fixture, {bool picking = false}) {
  fixture.put();
  if (picking) {
    Get.find<CompareController>().openPicker(CompareSide.second);
  }
  return const CompareView();
}

void main() {
  setUpAll(() => registerFallbackValue(CompareRange.month));

  screenCaptureTests('health-metrics/compare', {
    'overlaid': () => _screen(CompareFixture.overlaid()),
    'recovery-time': () => _screen(CompareFixture.recoveryTime()),
    'picking-second-metric': () =>
        _screen(CompareFixture.overlaid(), picking: true),
    'no-overlap': () => _screen(CompareFixture.noOverlap()),
    'loading': () => _screen(CompareFixture.loading()),
    'failed': () => _screen(CompareFixture.failed()),
    'offline': () => _screen(CompareFixture.offline()),
  });
}
