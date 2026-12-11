// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_copy.dart';
import 'package:heliolytics/app/modules/today/views/today_parts.dart';

/// The day card: the day's calories, the edit entry and one row per activity.
class TodayDayCard extends StatelessWidget {
  const TodayDayCard({super.key, required this.controller});

  final TodayController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TodayCard(
      children: [
        SizedBox(
          height: TdSize.sp26 + TdSize.sp1,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const TodayCaption(TodayCopy.day),
              Text(
                TodayCopy.kcal(controller.dayCaloriesKcal),
                style: todaySans(size: TdSize.fsXs, color: td.mut),
              ),
              const TdPill(label: TodayCopy.edit, tone: PillTone.well),
            ],
          ),
        ),
        for (final activity in controller.activities)
          _ActivityRow(activity: activity),
      ],
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.activity});

  final ActivityMetric activity;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final distance = activity.distanceM;
    return Row(
      spacing: TdSize.sp8,
      children: [
        Icon(_icon(activity.sportName), size: TdSize.sp14, color: td.acx),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                activity.sportName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: todaySans(
                  size: TdSize.fsSm,
                  weight: TdWeight.fwSemibold,
                  color: td.ink,
                  height: 1.05,
                ),
              ),
              Text(
                '${formatChartTime(activity.startedAt)}'
                '${distance == null ? '' : '${TodayCopy.separator}${TodayCopy.distance(distance)}'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: todaySans(
                  size: TdSize.fsTiny,
                  color: td.mut,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
        Text(
          TodayCopy.minutes(activity.durationSec),
          style: todaySans(size: TdSize.fsXs, color: td.mut),
        ),
      ],
    );
  }

  /// Pen draws footprints for runs and walks and a bike for rides.
  static IconData _icon(String sportName) {
    final name = sportName.toLowerCase();
    const rides = ['ride', 'bike', 'cycl', 'spin'];
    if (rides.any(name.contains)) return TdIcons.bike;
    return TdIcons.footprints;
  }
}
