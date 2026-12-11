// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/modules/activity/controllers/activity_controller.dart';
import 'package:heliolytics/app/modules/activity/views/activity_view.dart';

/// The Activity page for today, as the old shell's Activity tab shows it.
///
/// The page's route owns an untagged controller; this tab keeps its own under
/// a tag so opening a workout's page from Today never picks it up.
class ActivityTabView extends StatefulWidget {
  const ActivityTabView({super.key});

  @override
  State<ActivityTabView> createState() => _ActivityTabViewState();
}

class _ActivityTabViewState extends State<ActivityTabView> {
  static const String _tag = 'activity-tab';

  final ActivityController _controller = ActivityController(
    dayKey: todayDayKey(),
    activities: Get.find<ActivitiesService>(),
    series: Get.find<MetricSeriesService>(),
    notes: Get.find<NotesService>(),
  );

  @override
  void initState() {
    super.initState();
    Get.put<ActivityController>(_controller, tag: _tag);
  }

  @override
  void dispose() {
    Get.delete<ActivityController>(tag: _tag, force: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return ClipRRect(
      borderRadius: BorderRadius.circular(TdSize.rScreen),
      child: ColoredBox(
        color: colors.bg,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            TdSize.sp16,
            TdSize.sp18,
            TdSize.sp16,
            TdSize.sp16,
          ),
          child: ActivityPageBody(controller: _controller),
        ),
      ),
    );
  }
}
