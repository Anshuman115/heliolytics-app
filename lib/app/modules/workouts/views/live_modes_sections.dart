// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_button.dart';
import 'package:heliolytics/app/core/widgets/components/td_dot.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/modules/workouts/controllers/live_modes_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/live_modes_copy.dart';

/// A live card: the 26 px OpenPencil surface with its 14/20 padding.
class LiveModesCard extends StatelessWidget {
  const LiveModesCard({
    super.key,
    required this.child,
    this.gap = TdSize.sp12,
    this.padding = const EdgeInsets.symmetric(
      horizontal: TdSize.sp20,
      vertical: TdSize.sp14,
    ),
  });

  final Widget child;
  final double gap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: context.td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: gap,
        children: [child],
      ),
    );
  }
}

/// The card's first line: the caps caption on the left, a value or control
/// on the right.
class LiveModesSectionHead extends StatelessWidget {
  const LiveModesSectionHead({super.key, required this.caption, this.trailing});

  final String caption;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: TdSize.sp10,
      children: [
        Text(
          caption,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsCaption,
            fontWeight: TdWeight.fwMedium,
            color: context.td.mut,
            letterSpacing: TdSize.lsCaps,
            height: 14 / TdSize.fsCaption,
          ),
        ),
        const Spacer(),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// The value on the right of a section head.
class LiveModesHeadValue extends StatelessWidget {
  const LiveModesHeadValue(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsLabel,
        fontWeight: TdWeight.fwBold,
        color: context.td.ink,
        height: 17 / TdSize.fsLabel,
      ),
    );
  }
}

/// One dot per unit: done, the one in progress, then the rest.
class LiveModesDots extends StatelessWidget {
  const LiveModesDots({
    super.key,
    required this.total,
    required this.done,
    this.pending = false,
    this.chunk,
    this.gap = TdSize.sp8,
    this.rowGap = TdSize.sp12,
  });

  final int total;
  final int done;
  final bool pending;

  /// Rows of this many dots; null draws one row.
  final int? chunk;

  final double gap;

  /// The gap between dot rows; OpenPencil draws the rows 12 apart.
  final double rowGap;

  @override
  Widget build(BuildContext context) {
    final dots = <Widget>[
      for (var index = 0; index < total; index++)
        TdDot(
          kind: index < done
              ? DotKind.good
              : (pending && index == done ? DotKind.pending : DotKind.empty),
        ),
    ];
    final size = chunk;
    if (size == null || size <= 0 || dots.length <= size) {
      return Row(spacing: gap, children: dots);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: rowGap,
      children: [
        for (var start = 0; start < dots.length; start += size)
          Row(
            spacing: gap,
            children: dots.sublist(start, math.min(start + size, dots.length)),
          ),
      ],
    );
  }
}

/// Interval runs: the reps card with one dot per rep.
class LiveModesRepProgress extends StatelessWidget {
  const LiveModesRepProgress({super.key, required this.controller});

  final LiveModesController controller;

  @override
  Widget build(BuildContext context) {
    final total = controller.repCount ?? 0;
    return LiveModesCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          LiveModesSectionHead(
            caption: LiveModesCopy.repsDone(controller.currentRep, total),
            trailing: LiveModesHeadValue(
              LiveModesCopy.repPlan(
                controller.repCount,
                controller.repDistanceM,
              ),
            ),
          ),
          LiveModesDots(total: total, done: controller.repsDone, pending: true),
        ],
      ),
    );
  }
}

/// Indoor cardio: minutes in the target zone and the five zone segments.
class LiveModesZoneProgress extends StatelessWidget {
  const LiveModesZoneProgress({super.key, required this.controller});

  final LiveModesController controller;

  @override
  Widget build(BuildContext context) {
    final goal = controller.zoneGoalMinutes;
    final active = controller.targetZoneLow;
    return LiveModesCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          LiveModesSectionHead(
            caption: LiveModesCopy.inZone,
            trailing: LiveModesHeadValue(
              LiveModesCopy.inZoneMinutes(controller.inZoneMinutes, goal),
            ),
          ),
          LiveModesDots(
            total: goal,
            done: controller.inZoneMinutes,
            pending: controller.inZoneMinutes < goal,
            chunk: 10,
          ),
          _ZoneBar(active: active),
        ],
      ),
    );
  }
}

class _ZoneBar extends StatelessWidget {
  const _ZoneBar({required this.active});

  /// The zone the workout targets, drawn in accent; the rest stay well.
  final int? active;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      spacing: TdSize.sp4,
      children: [
        for (var zone = 1; zone <= 5; zone++)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              spacing: TdSize.sp4,
              children: [
                Container(
                  height: 8,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: zone == active ? colors.ac : colors.well,
                    borderRadius: BorderRadius.circular(TdSize.rXs),
                  ),
                ),
                Text(
                  'Z$zone',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsXs,
                    fontWeight: TdWeight.fwBold,
                    color: zone == active ? colors.ink : colors.mut,
                    height: 13 / TdSize.fsXs,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Strength, no rest running: the set count and the exercise.
class LiveModesSetProgress extends StatelessWidget {
  const LiveModesSetProgress({super.key, required this.controller});

  final LiveModesController controller;

  @override
  Widget build(BuildContext context) {
    final total = controller.setsTotal ?? 0;
    return LiveModesCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          LiveModesSectionHead(
            caption: LiveModesCopy.sets,
            trailing: LiveModesHeadValue(
              controller.exercise ?? LiveModesCopy.empty,
            ),
          ),
          LiveModesDots(total: total, done: controller.setsDone),
        ],
      ),
    );
  }
}

/// Strength rest: the set clock dots and the finished sets.
class LiveModesSetRows extends StatelessWidget {
  const LiveModesSetRows({super.key, required this.controller});

  final LiveModesController controller;

  @override
  Widget build(BuildContext context) {
    final total = controller.setsTotal ?? 0;
    final rows = controller.setRows;
    return LiveModesCard(
      gap: TdSize.sp10,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          LiveModesSectionHead(
            caption: LiveModesCopy.setClock,
            trailing: LiveModesDots(total: total, done: controller.setsDone),
          ),
          for (final row in rows) _SetRow(row: row),
        ],
      ),
    );
  }
}

class _SetRow extends StatelessWidget {
  const _SetRow({required this.row});

  final ({int n, int? durationSec, int? reps, int? kg}) row;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.only(top: TdSize.sp8),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          SizedBox(
            width: 48,
            child: Text(
              'Set ${row.n}',
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwRegular,
                color: colors.mut,
                height: 17 / TdSize.fsLabel,
              ),
            ),
          ),
          Text(
            LiveModesCopy.clock(row.durationSec),
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBodyLg,
              fontWeight: TdWeight.fwBold,
              color: colors.ink,
              height: 19 / TdSize.fsBodyLg,
            ),
          ),
          Expanded(child: Container(height: 1, color: colors.line)),
          Text(
            LiveModesCopy.setRow(row.reps, row.kg),
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwMedium,
              color: colors.ink,
              height: 17 / TdSize.fsLabel,
            ),
          ),
        ],
      ),
    );
  }
}

/// The rest buttons: add thirty seconds, or start the next set.
class LiveModesRestActions extends StatelessWidget {
  const LiveModesRestActions({super.key, required this.controller});

  final LiveModesController controller;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: TdSize.sp8,
      children: [
        SizedBox(
          width: 110,
          child: TdButton(
            label: LiveModesCopy.plus30,
            icon: TdIcons.plus,
            kind: ButtonKind.secondary,
            onPressed: controller.extendRest,
          ),
        ),
        Expanded(
          child: TdButton(
            label: LiveModesCopy.startSetText(controller.currentSet),
            icon: TdIcons.play,
            onPressed: controller.skipRest,
          ),
        ),
      ],
    );
  }
}

/// HIIT: the round count and one dot per round.
class LiveModesRoundProgress extends StatelessWidget {
  const LiveModesRoundProgress({super.key, required this.controller});

  final LiveModesController controller;

  @override
  Widget build(BuildContext context) {
    final total = controller.hiitRounds ?? 0;
    return LiveModesCard(
      gap: TdSize.sp6,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          LiveModesSectionHead(
            caption:
                '${LiveModesCopy.round} '
                '${LiveModesCopy.roundOf(controller.hiitRound, controller.hiitRounds)}',
          ),
          LiveModesDots(
            total: total,
            done: math.min(controller.hiitRound - 1, total),
            pending: true,
          ),
        ],
      ),
    );
  }
}

/// HIIT: one bar per round, the tallest the peak heart rate.
class LiveModesPeaks extends StatelessWidget {
  const LiveModesPeaks({super.key, required this.controller});

  final LiveModesController controller;

  static const double _maxBar = 54;
  static const double _minBar = 8;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final peaks = controller.roundPeaks;
    final rounds = controller.hiitRounds ?? peaks.length;
    final values = [for (final peak in peaks) peak.bpm];
    final low = values.isEmpty ? 0 : values.reduce(math.min);
    final high = values.isEmpty ? 1 : values.reduce(math.max);
    final span = math.max(1, high - low);
    final bars = <Widget>[
      for (var index = 0; index < rounds; index++)
        Expanded(
          child: Container(
            height: index < peaks.length
                ? 34 + (peaks[index].bpm - low) / span * 20
                : _minBar,
            decoration: BoxDecoration(
              color: index == peaks.length - 1 ? colors.ac : colors.well,
              borderRadius: BorderRadius.circular(
                index < peaks.length ? TdSize.rSm : TdSize.rXs,
              ),
            ),
          ),
        ),
    ];
    return LiveModesCard(
      gap: TdSize.sp10,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          LiveModesSectionHead(
            caption: LiveModesCopy.peakEachRound,
            trailing: LiveModesHeadValue(
              LiveModesCopy.peakBpm(
                values.isEmpty ? null : values.reduce(math.max),
              ),
            ),
          ),
          SizedBox(
            height: _maxBar,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: TdSize.sp8,
              children: bars,
            ),
          ),
        ],
      ),
    );
  }
}

/// Games: the effort score as five dots.
class LiveModesEffort extends StatelessWidget {
  const LiveModesEffort({super.key, required this.controller});

  final LiveModesController controller;

  static const int _scale = 5;

  @override
  Widget build(BuildContext context) {
    final effort = controller.effort;
    return LiveModesCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          LiveModesSectionHead(
            caption: LiveModesCopy.effort,
            trailing: LiveModesHeadValue(
              LiveModesCopy.effortOf(effort, _scale),
            ),
          ),
          LiveModesDots(total: _scale, done: (effort ?? 0).clamp(0, _scale)),
        ],
      ),
    );
  }
}

/// Games: the period split with one dot per period.
class LiveModesPeriods extends StatelessWidget {
  const LiveModesPeriods({super.key, required this.controller});

  final LiveModesController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final count = controller.periodCount;
    final split = controller.periodSplit;
    final current = controller.currentPeriod;
    return LiveModesCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp14,
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          Text(
            switch (split) {
              PeriodSplit.halves => 'HALVES',
              PeriodSplit.quarters => 'QUARTERS',
              PeriodSplit.periods || null => 'PERIODS',
            },
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              color: colors.mut,
              letterSpacing: TdSize.lsCaps,
              height: 14 / TdSize.fsCaption,
            ),
          ),
          const Spacer(),
          if (count != null)
            LiveModesDots(total: count, done: current - 1, pending: true)
          else
            Text(
              LiveModesCopy.roundOf(current, null),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 17 / TdSize.fsLabel,
              ),
            ),
        ],
      ),
    );
  }
}
