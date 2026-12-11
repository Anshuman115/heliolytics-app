// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';

import '../../../core/support/screen_harness.dart';
import 'trends_metric_fixtures.dart';

void main() {
  screenCaptureTests('trends/trends-hrv', {
    'day-view': () => _view(TrendsMetric.hrv, TrendPeriod.day),
    'w-view': () => _view(TrendsMetric.hrv, TrendPeriod.week),
    'm-view': () => _view(TrendsMetric.hrv, TrendPeriod.month),
    '6m-view': () => _view(TrendsMetric.hrv, TrendPeriod.sixMonths),
  });
}

Widget _view(TrendsMetric metric, TrendPeriod period) {
  metricControllerSync(metric: metric, period: period);
  return const TrendsView();
}
