// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/widgets/components/td_skeleton.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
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
    return IntrinsicHeight(
      child: Row(
        spacing: TdSize.sp8,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final id in order)
            Expanded(
              child: id == TodayCardId.sleep
                  ? TdTap(
                      onTap: onOpenSleep,
                      child: _SleepCard(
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
                        bars: controller.stepBars,
                        goal: controller.stepsGoal,
                        steps: controller.steps,
                        dimmed: dimmed,
                      ),
                    ),
            ),
        ],
      ),
    );
  }
}

class _SleepCard extends StatelessWidget {
  const _SleepCard({
    required this.session,
    required this.score,
    required this.dimmed,
    required this.tonight,
    required this.deleted,
    required this.napOnly,
  });

  static const double _height =
      TdSize.sp64 + TdSize.sp40 + TdSize.sp15 + TdSize.sp6;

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
    return TodayCard(
      minHeight: _height,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp15,
        horizontal: TdSize.sp12,
      ),
      gap: TodayCard.supportingGap,
      children: [
        SizedBox(
          height: TdSize.sp18 + TdSize.sp1,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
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
                child: Text(
                  score == null ? TodayCopy.dash : '$score',
                  style: todaySans(
                    size: TdSize.fsXs,
                    weight: TdWeight.fwBold,
                    color: td.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            night == null
                ? (deleted
                      ? TodayCopy.sleepDeleted
                      : tonight
                      ? TodayCopy.sleepNotYet
                      : napOnly
                      ? TodayCopy.noNightSleep
                      : TodayCopy.noSleep)
                : TodayCopy.sleepDuration(night.totalMins),
            style: todaySans(
              size: TdSize.fsH3,
              weight: TdWeight.fwBold,
              color: dimmed ? td.dim : td.ink,
              letterSpacing: -0.6,
              height: 1,
            ),
          ),
        ),
        if (night != null)
          TodayStageStrip(session: night)
        else
          SizedBox(
            height: TdSize.sp7,
            child: Row(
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
          ),
        Text(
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
      ],
    );
  }
}

class _StepsCard extends StatelessWidget {
  const _StepsCard({
    required this.bars,
    required this.goal,
    required this.steps,
    required this.dimmed,
  });

  static const double _height =
      TdSize.sp64 + TdSize.sp40 + TdSize.sp15 + TdSize.sp6;

  /// One step count per day of the week that ends on the shown day.
  final List<int?> bars;
  final int? goal;
  final int? steps;
  final bool dimmed;

  static const double _minHeight = TdSize.sp4;
  static const double _maxHeight = TdSize.sp20;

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
    return TodayCard(
      minHeight: _height,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp15,
        horizontal: TdSize.sp12,
      ),
      gap: TodayCard.supportingGap,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const TodayCaption(TodayCopy.stepsCaption),
            Icon(TdIcons.footprints, size: TdSize.sp13, color: td.acx),
          ],
        ),
        Text(
          TodayCopy.stepsValue(steps),
          style: todaySans(
            size: TdSize.fsH3,
            weight: TdWeight.fwBold,
            color: dimmed ? td.dim : td.ink,
            letterSpacing: -0.6,
            height: 1,
          ),
        ),
        SizedBox(
          height: TdSize.sp22,
          child: Row(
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
        ),
        Text(
          TodayCopy.stepsLine(steps, goal),
          style: todaySans(size: TdSize.fsTiny, color: td.mut),
        ),
      ],
    );
  }
}
