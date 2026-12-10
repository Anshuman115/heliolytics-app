// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';

import '../../../core/support/screen_harness.dart';
import 'trends_metric_fixtures.dart';

void main() {
  screenCaptureTests('trends/trends-hrv-sdnn', {
    'rmssd-selected': () => _view(
      TrendsMetric.hrv,
      TrendPeriod.month,
      HrvMeasure.rmssd,
    ),
    'sdnn-selected': () => _view(
      TrendsMetric.hrv,
      TrendPeriod.month,
      HrvMeasure.sdnn,
    ),
    'sdnn-no-data': () => _view(
      TrendsMetric.hrv,
      TrendPeriod.month,
      HrvMeasure.sdnn,
      noData: true,
    ),
    'sdnn-week': () => _view(
      TrendsMetric.hrv,
      TrendPeriod.week,
      HrvMeasure.sdnn,
    ),
  });
}

Widget _view(
  TrendsMetric metric,
  TrendPeriod period,
  HrvMeasure measure, {
  bool noData = false,
}) {
  metricControllerSync(
    metric: metric,
    period: period,
    measures: true,
    hrvMeasure: measure,
    sdnnNoData: noData,
  );
  return const TrendsView();
}
