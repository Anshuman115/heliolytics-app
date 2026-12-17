// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/week_summary.dart';
import 'package:heliolytics/app/modules/today/controllers/your_week_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_parts.dart';
import 'package:heliolytics/app/modules/today/views/your_week_copy.dart';
import 'package:heliolytics/app/modules/today/views/your_week_ring.dart';

/// Today › Your week: the seven rings of the week, the compare line against
/// last week and the days at goal.
///
/// The evening moment draws it for the shown week; the story page opens from
/// its tap.
class YourWeekCard extends StatelessWidget {
  const YourWeekCard({
    super.key,
    required this.week,
    required this.dayKey,
    this.stepGoal,
    this.onOpen,
  });

  /// The card's height in OpenPencil's evening frame.
  static const double height = 103;

  /// The week the card draws; null draws nothing.
  final WeekSummary? week;

  /// The day the card centres on, for the bold today letter.
  final String dayKey;

  /// The step goal the rings compare a day against; null draws a full arc.
  final int? stepGoal;

  /// The story page's entry; null keeps the card inert.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final summary = week;
    final days = summary?.days ?? const <WeekSummaryDay>[];
    if (summary == null || days.isEmpty) return const SizedBox.shrink();
    final pct = YourWeekController.changePctOf(summary, asOf: dayKey);
    final recorded = YourWeekController.recordedDaysOf(summary);
    final goalDays = YourWeekController.goalDaysOf(summary);
    final state = YourWeekController.stateOf(summary, asOf: dayKey);
    final todayIndex = days.indexWhere((day) => day.dayKey == dayKey);
    final card = TodayCard(
      height: height,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp14,
      ),
      gap: TdSize.sp8,
      children: [
        SizedBox(
          height: TdSize.sp13,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const TodayCaption(YourWeekCopy.caption),
              _compare(context, state, pct, recorded),
            ],
          ),
        ),
        SizedBox(
          height: TdSize.sp40 + TdSize.sp1,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var index = 0; index < days.length; index++)
                _RingColumn(
                  day: days[index],
                  letter: index < YourWeekCopy.dayLetters.length
                      ? YourWeekCopy.dayLetters[index]
                      : '',
                  letterColor: index == todayIndex ? td.ink : td.mut,
                  goal: stepGoal,
                ),
            ],
          ),
        ),
        Text(
          state == YourWeekState.onlyFourDaysRecorded
              ? YourWeekCopy.tooFewDays
              : YourWeekCopy.daysAtGoal(goalDays),
          style: todaySans(size: TdSize.fsXs, color: td.mut),
        ),
      ],
    );
    final tap = onOpen;
    if (tap == null) return card;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: tap,
      child: card,
    );
  }

  Widget _compare(
    BuildContext context,
    YourWeekState state,
    int? pct,
    int recorded,
  ) {
    final td = context.td;
    final String text;
    final Color color;
    switch (state) {
      case YourWeekState.roughWeek:
        if (pct == null) return const SizedBox.shrink();
        text = YourWeekCopy.stepsChange(pct);
        color = td.mut;
      case YourWeekState.onlyFourDaysRecorded:
        text = recorded == 0
            ? YourWeekCopy.noDaysRecorded
            : YourWeekCopy.daysRecorded(recorded);
        color = td.mut;
      case YourWeekState.sevenDaysUpOnLastWeek:
        // A flat week draws the up card without the compare line.
        if (pct == null || pct < 10) return const SizedBox.shrink();
        text = YourWeekCopy.stepsChange(pct);
        color = td.acx;
      case YourWeekState.loading:
      case YourWeekState.failedToLoad:
      case YourWeekState.weekStoryPage:
      case YourWeekState.dayByDayPage:
        return const SizedBox.shrink();
    }
    return Text(
      text,
      style: todaySans(
        size: TdSize.fsXs,
        weight: TdWeight.fwBold,
        color: color,
      ),
    );
  }
}

/// One day of the row: the 26 px ring over its day letter.
class _RingColumn extends StatelessWidget {
  const _RingColumn({
    required this.day,
    required this.letter,
    required this.letterColor,
    required this.goal,
  });

  final WeekSummaryDay day;
  final String letter;
  final Color letterColor;
  final int? goal;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: TdSize.sp4,
      children: [
        WeekRing(size: TdSize.sp26, day: day, goal: goal),
        Text(
          letter,
          style: todaySans(size: TdSize.fsTiny, color: letterColor),
        ),
      ],
    );
  }
}
