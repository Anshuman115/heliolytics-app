// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/all_metrics/views/all_metrics_view.dart';

import '../../../core/support/screen_harness.dart';
import '../all_metrics_test_support.dart';

Widget _screen(AllMetricsFixture fixture) {
  fixture.register();
  return const AllMetricsView();
}

void main() {
  screenCaptureTests('today/all-metrics', {
    '00-grouped-list': () => _screen(AllMetricsFixture()),
    '01-search-typing': () => _screen(
      AllMetricsFixture()..initialQuery = 'heart',
    ),
    '02-no-results': () => _screen(
      AllMetricsFixture()..initialQuery = 'sugar',
    ),
    '03-groups-collapsed': () => _screen(
      AllMetricsFixture()..collapsedAll = true,
    ),
    '04-loading': () => _screen(AllMetricsFixture()..pending = true),
    '05-failed-to-load': () => _screen(AllMetricsFixture()..failing = true),
    '06-offline-saved': () => _screen(
      AllMetricsFixture()
        ..offline = true
        ..savedAt = DateTime.now().subtract(const Duration(hours: 2)),
    ),
    '07-floors-and-on-your-feet': () => _screen(AllMetricsFixture()),
  });
}
