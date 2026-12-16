// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/today/controllers/your_week_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_copy.dart';
import 'package:heliolytics/app/modules/today/views/today_parts.dart';
import 'package:heliolytics/app/modules/today/views/your_week_copy.dart';
import 'package:heliolytics/app/modules/today/views/your_week_dots.dart';

/// The hero's height in OpenPencil's frame.
const double _heroHeight = 253;

/// The hero foot's height, which holds the hand note's 26 px box.
const double _footHeight = 30;

/// One comparison line's height.
const double _lineHeight = 17;

/// The week in numbers card's height.
const double _numbersHeight = 79;

/// The week story page's content: the steps a day hero, the week in numbers,
/// the comparison against last week and the day by day entry.
class YourWeekStory extends StatelessWidget {
  const YourWeekStory({super.key, required this.controller});

  final YourWeekController controller;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        _StoryHero(controller: controller),
        _NumbersCard(controller: controller),
        _ComparedCard(controller: controller),
        _DayByDayLink(controller: controller),
      ],
    );
  }
}

/// The 253 px hero: the week picker, the steps a day and the day dots.
class _StoryHero extends StatelessWidget {
  const _StoryHero({required this.controller});

  final YourWeekController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final pct = controller.stepsChangePct;
    final steps = controller.stepsPerDay;
    final busiest = controller.busiestDay;
    final note = controller.storyNote;
    return TodayCard(
      height: _heroHeight,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp16,
      ),
      gap: TdSize.sp6,
      children: [
        SizedBox(
          height: TdSize.sp22,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const TodayCaption(YourWeekCopy.stepsADay),
              _WeekPicker(controller: controller),
            ],
          ),
        ),
        SizedBox(
          height: TdSize.sp64,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              todayHeroNumber(
                steps == null ? TodayCopy.dash : YourWeekCopy.stepsValue(steps),
              ),
              if (pct != null && pct > 0) _ChangeChip(pct: pct),
            ],
          ),
        ),
        SizedBox(
          height: WeekDotColumns.height,
          child: WeekDotColumns(
            counts: controller.stepDots,
            accentIndex: busiest == null
                ? -1
                : controller.days.indexWhere((day) => day.dayKey == busiest),
          ),
        ),
        SizedBox(
          height: _footHeight,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                YourWeekCopy.oneDot,
                style: todaySans(size: TdSize.fsXs, color: td.mut),
              ),
              if (note != null && note.isNotEmpty)
                TdHandNote(note, size: TdHandNoteSize.compact),
            ],
          ),
        ),
      ],
    );
  }
}

/// The week the page draws, with a chevron each side; the forward chevron
/// stops at the week today falls in.
class _WeekPicker extends StatelessWidget {
  const _WeekPicker({required this.controller});

  final YourWeekController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final thisWeek = controller.isThisWeek;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: TdSize.sp6,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => controller.selectDay(
            shiftDayKey(controller.weekStart, -YourWeekController.weekDays),
          ),
          child: Icon(TdIcons.chevronLeft, size: TdSize.sp14, color: td.mut),
        ),
        Text(
          YourWeekCopy.weekRange(controller.weekStart, controller.weekEnd),
          style: todaySans(
            size: TdSize.fsXs,
            weight: TdWeight.fwBold,
            color: td.ink,
          ),
        ),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: thisWeek
              ? null
              : () => controller.selectDay(
                  shiftDayKey(
                    controller.weekStart,
                    YourWeekController.weekDays,
                  ),
                ),
          child: Icon(
            TdIcons.chevronRight,
            size: TdSize.sp14,
            color: thisWeek ? td.dim : td.mut,
          ),
        ),
      ],
    );
  }
}

/// The `+12%` pill beside the hero number.
class _ChangeChip extends StatelessWidget {
  const _ChangeChip({required this.pct});

  final int pct;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      height: TdSize.sp18 + TdSize.sp1,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp3,
        horizontal: TdSize.sp8,
      ),
      decoration: BoxDecoration(
        color: td.ac,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp4,
        children: [
          Icon(TdIcons.arrowUpRight, size: TdSize.sp11, color: td.onac),
          Text(
            '+$pct%',
            style: todaySans(
              size: TdSize.fsXs,
              weight: TdWeight.fwBold,
              color: td.onac,
            ),
          ),
        ],
      ),
    );
  }
}

/// The week in numbers: active minutes, workouts and the average night.
class _NumbersCard extends StatelessWidget {
  const _NumbersCard({required this.controller});

  final YourWeekController controller;

  @override
  Widget build(BuildContext context) {
    final asleep = controller.avgAsleepMins;
    return TodayCard(
      height: _numbersHeight,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp14,
      ),
      gap: TdSize.sp5,
      children: [
        const SizedBox(
          height: TdSize.sp13,
          child: Row(children: [TodayCaption(YourWeekCopy.weekInNumbers)]),
        ),
        SizedBox(
          height: TdSize.sp40 + TdSize.sp1,
          child: Row(
            spacing: TdSize.sp6,
            children: [
              Expanded(
                child: _Signal(
                  label: YourWeekCopy.activeMin,
                  value: '${controller.activeMinTotal}',
                ),
              ),
              Expanded(
                child: _Signal(
                  label: YourWeekCopy.workouts,
                  value: '${controller.workoutsTotal}',
                ),
              ),
              Expanded(
                child: _Signal(
                  label: YourWeekCopy.avgAsleep,
                  value: asleep == null
                      ? TodayCopy.dash
                      : formatSleepMins(asleep),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Signal extends StatelessWidget {
  const _Signal({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      height: TdSize.sp40 + TdSize.sp1,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp5,
        horizontal: TdSize.sp8,
      ),
      decoration: BoxDecoration(
        color: td.well,
        borderRadius: BorderRadius.circular(TdSize.rLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp1,
        children: [
          Text(
            label,
            style: todaySans(size: TdSize.fsTiny, color: td.mut),
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: todaySans(
              size: TdSize.fsBodyLg,
              weight: TdWeight.fwBold,
              color: td.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// The comparison against last week, one 17 px line per change.
class _ComparedCard extends StatelessWidget {
  const _ComparedCard({required this.controller});

  final YourWeekController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final pct = controller.stepsChangePct;
    final workouts = controller.workoutsDelta;
    final busiest = controller.busiestDay;
    final lines = <(IconData, String)>[
      if (pct != null && pct != 0)
        (
          pct > 0 ? TdIcons.arrowUpRight : TdIcons.arrowDownRight,
          pct > 0 ? YourWeekCopy.stepsUp(pct) : YourWeekCopy.stepsDown(pct),
        ),
      if (workouts != null && workouts != 0)
        (TdIcons.dumbbell, YourWeekCopy.workoutsChange(workouts)),
      if (busiest != null) (TdIcons.star, YourWeekCopy.busiest(busiest)),
    ];
    return TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp14,
      ),
      gap: TdSize.sp9,
      children: [
        const SizedBox(
          height: TdSize.sp13,
          child: Row(children: [TodayCaption(YourWeekCopy.againstLastWeek)]),
        ),
        for (final (icon, text) in lines)
          SizedBox(
            height: _lineHeight,
            child: Row(
              spacing: TdSize.sp8,
              children: [
                Icon(icon, size: TdSize.sp14, color: td.acx),
                Text(
                  text,
                  style: todaySans(
                    size: TdSize.fsLabel,
                    weight: TdWeight.fwSemibold,
                    color: td.ink,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The entry to the day by day list.
class _DayByDayLink extends StatelessWidget {
  const _DayByDayLink({required this.controller});

  final YourWeekController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: controller.openDayByDay,
      child: Container(
        padding: const EdgeInsets.all(TdSize.sp14),
        decoration: BoxDecoration(
          color: td.card,
          borderRadius: BorderRadius.circular(TdSize.rCard),
        ),
        child: Row(
          spacing: TdSize.sp8,
          children: [
            Icon(TdIcons.list, size: TdSize.sp14, color: td.acx),
            Text(
              YourWeekCopy.dayByDay,
              style: todaySans(
                size: TdSize.fsLabel,
                weight: TdWeight.fwBold,
                color: td.ink,
              ),
            ),
            const Spacer(),
            Text(
              YourWeekCopy.daysCount,
              style: todaySans(size: TdSize.fsXs, color: td.mut),
            ),
            Icon(TdIcons.chevronRight, size: TdSize.sp14, color: td.mut),
          ],
        ),
      ),
    );
  }
}
