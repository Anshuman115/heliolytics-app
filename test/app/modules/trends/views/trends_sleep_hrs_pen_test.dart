// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';

import '../../../core/support/screen_harness.dart';
import 'trends_metric_fixtures.dart';

void main() {
  screenCaptureTests('trends/trends-sleep-hrs', {
    'day-view': () => _view(TrendPeriod.day),
    'w-view': () => _view(TrendPeriod.week),
    'm-view': () => _view(TrendPeriod.month),
    '6m-view': () => _view(TrendPeriod.sixMonths),
  });
}

Widget _view(TrendPeriod period) {
  metricControllerSync(
    metric: TrendsMetric.sleepHrs,
    period: period,
    notes: sleepHrsNotes(),
  );
  return const TrendsView();
}
