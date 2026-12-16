// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';

import '../../../core/support/screen_harness.dart';
import 'trends_metric_fixtures.dart';

void main() {
  screenCaptureTests('trends/trends-efficiency', {
    'day-view': () => _view(TrendPeriod.day),
    'trend-disabled': () => _view(TrendPeriod.week),
  });
}

Widget _view(TrendPeriod period) {
  final controller = metricControllerSync(
    metric: TrendsMetric.efficiency,
    period: period,
    notes: efficiencyNotes(),
  );
  if (period != TrendPeriod.day) {
    controller.efficiencyDay.value = efficiencyDayFixture();
  }
  return const TrendsView();
}
