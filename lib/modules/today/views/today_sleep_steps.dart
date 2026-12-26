// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/widgets/components/td_skeleton.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/text_width.dart';
import 'package:heliolytics/core/widgets/value_fade.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/data/models/today_layout.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/modules/today/views/today_copy.dart';
import 'package:heliolytics/modules/today/views/today_parts.dart';

/// The sleep and steps cards side by side: the night's score, length and
/// stage strip next to the day's steps and the week's step bars.
class TodaySleepSteps extends StatelessWidget {
  const TodaySleepSteps({
    super.key,
    required this.controller,
    this.dimmed = false,
    this.order = const [TodayCardId.sleep, TodayCardId.load],
    required this.onOpenSleep,
    required this.onOpenSteps,
  });

  final TodayController controller;

  /// Opens the page behind the sleep half: the night, or the deleted-sleep
  /// list when the night was deleted.
  final VoidCallback onOpenSleep;

  /// Opens the Steps page.
  final VoidCallback onOpenSteps;

  /// Draws the pair for a day the page cannot vouch for: the numbers keep
  /// their place and lose their ink.
  final bool dimmed;

  /// The cards of this row, left to right: sleep, load or both.
  final List<TodayCardId> order;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    final day = controller.displayedDayKey;
    final cards = [
      for (final id in order)
        id == TodayCardId.sleep
            ? TdTap(
                onTap: onOpenSleep,
                child: _SleepCard(
                  dayKey: day,
                  session: controller.mainSleep,
                  score: controller.sleepScore,
                  dimmed: dimmed,
                  tonight: controller.nightAhead,
                  deleted: controller.sleepDeleted,
                  napOnly: controller.napOnly,
                ),
              )
            : TdTap(
                onTap: onOpenSteps,
                child: _StepsCard(
                  dayKey: day,
                  bars: controller.stepBars,
                  goal: controller.stepsGoal,
                  steps: controller.steps,
                  dimmed: dimmed,
                ),
              ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final column =
            (constraints.maxWidth - TdSize.sp8) / 2 - _PairCard.side * 2;
        if (cards.length > 1 && _widestLine(context) > column) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp8,
            children: cards,
          );
        }
        return IntrinsicHeight(
          child: Row(
            spacing: TdSize.sp8,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [for (final card in cards) Expanded(child: card)],
          ),
        );
      },
    );
  }

  /// The widest line of the two cards that must not break: a head with its
  /// chip, or a figure. Past half the page the cards stand in one column.
  double _widestLine(BuildContext context) {
    final value = _PairCard.valueStyle(context.td.ink);
    final caption = todaySans(
      size: TdSize.fsXs,
      weight: TdWeight.fwMedium,
      color: context.td.mut,
      letterSpacing: TdSize.lsCaps,
    );
    final chip = todaySans(
      size: TdSize.fsXs,
      weight: TdWeight.fwBold,
      color: context.td.ink,
    );
    final night = controller.mainSleep;
    return [
      textWidth(context, TodayCopy.sleep, caption) +
          TdSize.sp8 * 3 +
          textWidth(
            context,
            '${controller.sleepScore ?? TodayCopy.dash}',
            chip,
          ),
      textWidth(context, TodayCopy.stepsCaption, caption) +
          TdSize.sp8 +
          TdSize.sp13,
      if (night != null)
        textWidth(context, TodayCopy.sleepDuration(night.totalMins), value),
      textWidth(context, TodayCopy.stepsValue(controller.steps), value),
    ].reduce(math.max);
  }
}

/// One card of the pair. The two share their head's height, their value's top
/// line and, from the bottom, the chart slot over the foot line, so they stay
/// level whatever each one holds.
class _PairCard extends StatelessWidget {
  const _PairCard({
    required this.head,
    required this.value,
    required this.chart,
    required this.foot,
  });

  static const double side = TdSize.sp12;
  static const double _height =
      TdSize.sp64 + TdSize.sp40 + TdSize.sp15 + TdSize.sp6;

  /// The caption and what stands at the head's far end.
  final List<Widget> head;
  final Widget value;
  final Widget chart;
  final Widget foot;

  static TextStyle valueStyle(Color color) => todaySans(
    size: TdSize.fsH3,
    weight: TdWeight.fwBold,
    color: color,
    letterSpacing: -0.6,
    height: 1,
  );

  @override
  Widget build(BuildContext context) {
    // The score chip is the taller head: its text line, which layout rounds up
    // to a whole pixel, and its padding.
    final headHeight =
        MediaQuery.textScalerOf(context).scale(TdSize.sp13).ceilToDouble() +
        TdSize.sp6;
    return TodayCard(
      minHeight: _height,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp15,
        horizontal: side,
      ),
      // The chart slot brings the rest of the room over its tallest bar.
      gap: TdSize.sp3,
      spaceBetween: true,
      children: [
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TodayCard.supportingGap,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: headHeight),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: head,
              ),
            ),
            value,
          ],
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TodayCard.supportingGap,
          children: [
            SizedBox(
              height: TdSize.sp22,
              child: Align(alignment: Alignment.bottomLeft, child: chart),
            ),
            foot,
          ],
        ),
      ],
    );
  }
}

class _SleepCard extends StatelessWidget {
  const _SleepCard({
    required this.dayKey,
    required this.session,
    required this.score,
    required this.dimmed,
    required this.tonight,
    required this.deleted,
    required this.napOnly,
  });

  final String dayKey;
  final SleepSession? session;
  final int? score;
  final bool dimmed;

  /// The night has no main session because the user deleted it.
  final bool deleted;

  /// The day has a nap but no night, so the strap was worn.
  final bool napOnly;

  /// Today before the waking window: the night is still going, so the card
  /// must not claim the strap was off.
  final bool tonight;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final night = session;
    final value = night == null
        ? (deleted
              ? TodayCopy.sleepDeleted
              : tonight
              ? TodayCopy.sleepNotYet
              : napOnly
              ? TodayCopy.noNightSleep
              : TodayCopy.noSleep)
        : TodayCopy.sleepDuration(night.totalMins);
    final chip = score == null ? TodayCopy.dash : '$score';
    return _PairCard(
      head: [
        const TodayCaption(TodayCopy.sleep),
        Container(
          padding: const EdgeInsets.symmetric(
            vertical: TdSize.sp3,
            horizontal: TdSize.sp8,
          ),
          decoration: BoxDecoration(
            color: td.well,
            borderRadius: BorderRadius.circular(TdSize.rPill),
          ),
          child: ValueFade(
            entity: dayKey,
            value: chip,
            child: Text(
              chip,
              style: todaySans(
                size: TdSize.fsXs,
                weight: TdWeight.fwBold,
                color: td.ink,
                height: TdSize.sp13 / TdSize.fsXs,
              ),
            ),
          ),
        ),
      ],
      value: ValueFade(
        entity: dayKey,
        value: value,
        child: Text(
          value,
          style: _PairCard.valueStyle(dimmed ? td.dim : td.ink),
        ),
      ),
      chart: night != null
          ? TodayStageStrip(session: night)
          : Row(
              mainAxisSize: MainAxisSize.min,
              spacing: TdSize.sp5,
              children: [
                for (var index = 0; index < 6; index++)
                  const TdSkeleton(
                    width: TdSize.sp10,
                    height: TdSize.sp7,
                    radius: TdSize.rPill,
                    tone: SkeletonTone.dl,
                  ),
              ],
            ),
      foot: Text(
        night == null
            ? (deleted
                  ? TodayCopy.sleepDeletedNote
                  : tonight
                  ? TodayCopy.sleepAfterWake
                  : TodayCopy.noSession)
            : '${formatChartTime(night.startedAt)}'
                  '${TodayCopy.range}'
                  '${formatChartTime(night.endedAt)}',
        style: todaySans(
          size: TdSize.fsTiny,
          color: night == null ? td.acx : td.mut,
        ),
      ),
    );
  }
}

class _StepsCard extends StatelessWidget {
  const _StepsCard({
    required this.dayKey,
    required this.bars,
    required this.goal,
    required this.steps,
    required this.dimmed,
  });

  final String dayKey;

  /// One step count per day of the week that ends on the shown day.
  final List<int?> bars;
  final int? goal;
  final int? steps;
  final bool dimmed;

  static const double _minHeight = TdSize.sp4;

  /// As tall as the sleep stages, so both cards keep the same room under the
  /// value.
  static const double _maxHeight = TdSize.sp16;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    var most = 1;
    for (final bar in bars) {
      if (bar != null && bar > most) most = bar;
    }
    final heights = [
      for (final bar in bars)
        ((bar ?? 0) / most * _maxHeight).clamp(_minHeight, _maxHeight),
    ];
    final value = TodayCopy.stepsValue(steps);
    return _PairCard(
      head: [
        const TodayCaption(TodayCopy.stepsCaption),
        Icon(TdIcons.footprints, size: TdSize.sp13, color: td.acx),
      ],
      value: ValueFade(
        entity: dayKey,
        value: value,
        child: Text(
          value,
          style: _PairCard.valueStyle(dimmed ? td.dim : td.ink),
        ),
      ),
      chart: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: TdSize.sp2,
        children: [
          for (var i = 0; i < heights.length; i++)
            Expanded(
              child: Container(
                height: heights[i],
                decoration: BoxDecoration(
                  color: bars[i] == null
                      ? td.dl
                      : !dimmed && i == heights.length - 1
                      ? td.ac
                      : td.df,
                  borderRadius: BorderRadius.circular(TdSize.rBar),
                ),
              ),
            ),
        ],
      ),
      foot: Text(
        TodayCopy.stepsLine(steps, goal),
        style: todaySans(size: TdSize.fsTiny, color: td.mut),
      ),
    );
  }
}
