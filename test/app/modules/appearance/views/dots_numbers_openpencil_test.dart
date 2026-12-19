// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/number_style.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/services/storage/number_style_storage.dart';
import 'package:heliolytics/app/modules/health_metrics/views/steps_view.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/sleep_plan_view.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_view.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';

import '../../../core/support/screen_harness.dart';
import '../../../../support/memory_settings.dart';
import '../../health_metrics/health_metrics_test_support.dart';
import '../../sleep_plan/views/sleep_plan_view_support.dart';
import '../../today/today_test_support.dart';
import '../../trends/views/trends_metric_fixtures.dart';

/// The four approved `you-settings/dots-numbers` frames, drawn by the screens
/// that carry the number: Today recovery, Steps, Sleep plan lights out and
/// Trends Breath.
void main() {
  setUpAll(() => registerFallbackValue(const DayBundle()));
  screenCaptureTests('you-settings/dots-numbers', {
    '00-recovery': _recovery,
    '01-steps': _steps,
    '02-time': _sleepPlan,
    '03-decimal': _breath,
  });
}

/// Puts the phone's number style on Dots, as the Appearance screen stores it.
void _dots() {
  final storage = NumberStyleStorage(testSettings);
  storage.style.value = NumberStyle.dots;
  Get.put<NumberStyleStorage>(storage, permanent: true);
}

Widget _recovery() {
  final fixture = openPencilGoodMorning();
  Get.put(fixture.put());
  addTearDown(() => Get.delete<TodayController>(force: true));
  _dots();
  return const TodayView();
}

Widget _steps() {
  StepsFixture.hourlyBars().put();
  _dots();
  return const StepsView();
}

Widget _sleepPlan() {
  SleepPlanFixture.set().put();
  _dots();
  return const SleepPlanView();
}

Widget _breath() {
  metricControllerSync(metric: TrendsMetric.breath, period: TrendPeriod.month);
  _dots();
  return const TrendsView();
}
