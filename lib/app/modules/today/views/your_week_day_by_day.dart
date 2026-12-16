// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/week_summary.dart';
import 'package:heliolytics/app/modules/today/controllers/your_week_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_parts.dart';
import 'package:heliolytics/app/modules/today/views/your_week_copy.dart';
import 'package:heliolytics/app/modules/today/views/your_week_ring.dart';

/// The day by day page: seven rows of steps, active minutes and the night
/// after each day.
class YourWeekDayByDay extends StatelessWidget {
  const YourWeekDayByDay({super.key, required this.controller});

  /// The list card's side padding.
  static const double _cardPadding = TdSize.sp14;

  /// One row's height in OpenPencil's frame.
  static const double _rowHeight = 51;

  /// The row's top and bottom padding.
  static const double _rowPadding = TdSize.sp10;

  final YourWeekController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final days = controller.days;
    final goal = controller.stepGoal.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: TdSize.sp6),
          child: SizedBox(
            height: TdSize.sp13,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  YourWeekCopy.weekRange(
                    controller.weekStart,
                    controller.weekEnd,
                    caps: true,
                  ),
                  style: todaySans(
                    size: TdSize.fsXs,
                    weight: TdWeight.fwMedium,
                    color: td.mut,
                  ),
                ),
                Text(
                  YourWeekCopy.stepsActiveAsleep,
                  style: todaySans(size: TdSize.fsXs, color: td.mut),
                ),
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(
            vertical: TdSize.sp2,
            horizontal: _cardPadding,
          ),
          decoration: BoxDecoration(
            color: td.card,
            borderRadius: BorderRadius.circular(TdSize.rCard),
          ),
          child: Column(
            children: [
              for (var index = 0; index < days.length; index++)
                _DayRow(
                  day: days[index],
                  goal: goal,
                  sport: controller.sportFor(days[index].dayKey),
                  asleepMins: controller.asleepMins(days[index].dayKey),
                  tonight: controller.isTonight(days[index].dayKey),
                  last: index == days.length - 1,
                ),
            ],
          ),
        ),
        Text(
          YourWeekCopy.asleepCounts,
          style: todaySans(size: TdSize.fsXs, color: td.mut),
        ),
      ],
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({
    required this.day,
    required this.goal,
    required this.sport,
    required this.asleepMins,
    required this.tonight,
    required this.last,
  });

  final WeekSummaryDay day;
  final int? goal;
  final String? sport;
  final int? asleepMins;
  final bool tonight;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final recorded = day.recorded;
    final steps = day.steps;
    final active = day.activeMin;
    final asleep = asleepMins;
    return SizedBox(
      height: YourWeekDayByDay._rowHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: td.line)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: YourWeekDayByDay._rowPadding,
          ),
          child: Row(
            spacing: TdSize.sp12,
            children: [
              WeekRing(size: TdSize.sp28 + TdSize.sp2, day: day, goal: goal),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: TdSize.sp1,
                  children: [
                    Row(
                      spacing: TdSize.sp6,
                      children: [
                        Flexible(
                          child: Text(
                            YourWeekCopy.dayTitle(day.dayKey),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: todaySans(
                              size: TdSize.fsLabelPlus,
                              weight: TdWeight.fwBold,
                              color: recorded ? td.ink : td.dim,
                            ),
                          ),
                        ),
                        if (recorded && sport != null)
                          Icon(
                            _sportIcon(sport!),
                            size: TdSize.sp12,
                            color: td.acx,
                          ),
                      ],
                    ),
                    Text(
                      recorded && steps != null && active != null
                          ? YourWeekCopy.dayRow(steps, active)
                          : YourWeekCopy.nothingRecorded,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: todaySans(size: TdSize.fsXs, color: td.mut),
                    ),
                  ],
                ),
              ),
              if (asleep != null)
                Row(
                  spacing: TdSize.sp4,
                  children: [
                    Icon(TdIcons.moon, size: TdSize.sp12, color: td.mut),
                    Text(
                      YourWeekCopy.asleep(asleep),
                      style: todaySans(
                        size: TdSize.fsSm,
                        weight: TdWeight.fwSemibold,
                        color: td.ink,
                      ),
                    ),
                  ],
                )
              else if (tonight)
                Text(
                  YourWeekCopy.tonight,
                  style: todaySans(
                    size: TdSize.fsSm,
                    weight: TdWeight.fwSemibold,
                    color: td.dim,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// OpenPencil draws footprints for runs and walks, a bike for rides and a dumbbell
  /// for strength work.
  static IconData _sportIcon(String name) {
    final lower = name.toLowerCase();
    const rides = ['ride', 'bike', 'cycl', 'spin'];
    if (rides.any(lower.contains)) return TdIcons.bike;
    const strength = ['weight', 'strength', 'gym', 'lift'];
    if (strength.any(lower.contains)) return TdIcons.dumbbell;
    return TdIcons.footprints;
  }
}
