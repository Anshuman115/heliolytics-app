// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/sleep_metric_trend_view.dart';

/// The Trends · Sleep hrs body: the Day frame and the W, M and 6M frames.
class SleepHrsTrendView extends StatelessWidget {
  const SleepHrsTrendView({super.key, required this.controller});

  final TrendsController controller;

  @override
  Widget build(BuildContext context) {
    return SleepMetricTrendView(
      controller: controller,
      kind: SleepMetricKind.sleepHrs,
    );
  }
}
