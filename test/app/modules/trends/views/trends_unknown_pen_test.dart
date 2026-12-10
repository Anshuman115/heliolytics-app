// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';

import '../../../core/support/screen_harness.dart';
import 'trends_metric_fixtures.dart';

void main() {
  screenCaptureTests('trends/trends-unknown', {
    'unknown-metric': () => _view(),
  });
}

Widget _view() {
  final controller = metricControllerSync(
    metric: TrendsMetric.recovery,
    period: TrendPeriod.day,
  );
  controller.unknownMetric.value = true;
  return const TrendsView();
}
