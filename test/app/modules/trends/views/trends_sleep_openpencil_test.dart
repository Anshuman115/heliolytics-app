// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';

import '../../../core/support/screen_harness.dart';
import 'trends_sleep_fixtures.dart';

void main() {
  screenCaptureTests('trends/trends-sleep', {
    'day-view': () => _view(TrendPeriod.day),
    'w-view': () => _view(TrendPeriod.week),
    'm-view': () => _view(TrendPeriod.month),
    '6m-view': () => _view(TrendPeriod.sixMonths),
    'stages-partial': () => _view(TrendPeriod.day, partial: true),
  });
}

Widget _view(TrendPeriod period, {bool partial = false}) {
  sleepController(period: period, partial: partial);
  return const TrendsView();
}
