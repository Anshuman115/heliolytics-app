// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_copy.dart';
import 'package:heliolytics/app/modules/today/views/today_parts.dart';

/// The day card: the day's calories, the edit entry and one row per activity.
class TodayDayCard extends StatelessWidget {
  const TodayDayCard({
    super.key,
    required this.controller,
    this.stale = false,
    this.compact = false,
    this.showEdit = true,
    this.onEdit,
    this.onAdd,
    this.onActivityTap,
  });

  final TodayController controller;

  /// Names the day the rows belong to instead of counting its calories.
  final bool stale;

  /// The Edit Today frames draw a 13 px head instead of the 27 px one.
  final bool compact;

  /// Draws the Edit entry. The sheet and dialog frames leave it out.
  final bool showEdit;

  /// Opens Today edit from the Edit entry.
  final VoidCallback? onEdit;

  /// The shell's way into the activity tab from the empty day card.
  final VoidCallback? onAdd;

  /// Opens the activity page on the tapped row's activity.
  final void Function(ActivityMetric activity)? onActivityTap;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    final td = context.td;
    final pastDay = !controller.isTodaySelected && !stale;
    return TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TodayCard.supportingVertical,
        horizontal: TdSize.sp14,
      ),
      gap: TodayCard.supportingGap,
      children: [
        SizedBox(
          height: compact ? TdSize.sp13 : TdSize.sp26 + TdSize.sp1,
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
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onEdit,
                  child: const TdPill(
                    label: TodayCopy.edit,
                    tone: PillTone.well,
                  ),
                ),
            ],
          ),
        ),
        if (controller.activities.isEmpty)
          TodayEmptyActivities(onAdd: onAdd)
        else
          for (final activity in controller.activities)
            TodayActivityRow(
              activity: activity,
              onTap: onActivityTap == null
                  ? null
                  : () => onActivityTap!(activity),
            ),
      ],
    );
  }
}
