// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';

/// The Trends page as the shell's Trends tab shows it.
///
/// The tab keeps its own controller under the shell's trends tag, so a link
/// from another screen reaches this selection.
class TrendsTabView extends StatefulWidget {
  const TrendsTabView({super.key});

  @override
  State<TrendsTabView> createState() => _TrendsTabViewState();
}

class _TrendsTabViewState extends State<TrendsTabView> {
  static const String _tag = ShellNavController.trendsTag;

  final TrendsController _controller = TrendsController(
    TrendsService(
      dailyMetrics: Get.find<DailyMetricsService>(),
      series: Get.find<MetricSeriesService>(),
      sleep: Get.find<SleepService>(),
      activities: Get.find<ActivitiesService>(),
    ),
    normal: Get.find<YourNormalService>(),
    notes: Get.find<NotesService>(),
  );

  @override
  void initState() {
    super.initState();
    Get.put<TrendsController>(_controller, tag: _tag);
  }

  @override
  void dispose() {
    Get.delete<TrendsController>(tag: _tag, force: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const TrendsView(tag: _tag);
}
