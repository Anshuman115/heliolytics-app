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
  const TodayDayCard({
    super.key,
    required this.controller,
    this.stale = false,
    this.showEdit = true,
  });

  final TodayController controller;

  /// Names the day the rows belong to instead of counting its calories.
  final bool stale;

  /// Draws the Edit entry. The sheet and dialog frames leave it out.
  final bool showEdit;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final pastDay = !controller.isTodaySelected && !stale;
    return TodayCard(
      children: [
        SizedBox(
          height: TdSize.sp26 + TdSize.sp1,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              TodayCaption(
                pastDay ? TodayCopy.activitiesCaption : TodayCopy.day,
              ),
              Text(
                stale
                    ? controller.displayedShortDay
                    : TodayCopy.kcal(controller.dayCaloriesKcal),
                style: todaySans(size: TdSize.fsXs, color: td.mut),
              ),
              if (showEdit)
                const TdPill(label: TodayCopy.edit, tone: PillTone.well),
            ],
          ),
        ),
        if (controller.activities.isEmpty)
          const _EmptyActivities()
        else
          for (final activity in controller.activities)
            _ActivityRow(activity: activity),
      ],
    );
  }
}

/// The day without a workout: what the strap is doing about it and the entry
/// to add one by hand.
class _EmptyActivities extends StatelessWidget {
  const _EmptyActivities();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: TdSize.sp40 + TdSize.sp10,
      child: Row(
        spacing: TdSize.sp8,
        children: [
          Icon(TdIcons.footprints, size: TdSize.sp16, color: td.dim),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp2,
              children: [
                Text(
                  TodayCopy.noActivities,
                  style: todaySans(
                    size: TdSize.fsLabel,
                    weight: TdWeight.fwSemibold,
                    color: td.ink,
                  ),
                ),
                Text(
                  TodayCopy.autoDetectOn,
                  style: todaySans(size: TdSize.fsXs, color: td.mut),
                ),
              ],
            ),
          ),
          const TodayInkChip(label: TodayCopy.add),
        ],
      ),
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
