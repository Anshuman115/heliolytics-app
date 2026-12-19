// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/core/widgets/components/td_skeleton.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_copy.dart';
import 'package:heliolytics/app/modules/today/views/today_parts.dart';

/// The sleep and load cards side by side: the night's score, length and stage
/// strip next to the week's load bars and today's steps.
class TodaySleepLoad extends StatelessWidget {
  const TodaySleepLoad({
    super.key,
    required this.controller,
    this.dimmed = false,
    this.showSleep = true,
    this.showLoad = true,
    required this.onOpenSleep,
    required this.onOpenLoad,
  });

  final TodayController controller;

  /// Opens the page behind the sleep half: the night, or the deleted-sleep
  /// list when the night was deleted.
  final VoidCallback onOpenSleep;

  /// Opens the page behind the load half: Steps.
  final VoidCallback onOpenLoad;

  /// Draws the pair for a day the page cannot vouch for: the numbers keep
  /// their place and lose their ink.
  final bool dimmed;

  /// Whether the layout still shows the sleep card.
  final bool showSleep;

  /// Whether the layout still shows the load card.
  final bool showLoad;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        spacing: TdSize.sp8,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showSleep)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onOpenSleep,
                child: _SleepCard(
                  session: controller.mainSleep,
                  score: controller.sleepScore,
                  dimmed: dimmed,
                  tonight: controller.nightAhead,
                  deleted: controller.sleepDeleted,
                ),
              ),
            ),
          if (showLoad)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onOpenLoad,
                child: _LoadCard(
                  bars: controller.loadBars,
                  value: controller.trainingLoad,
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
  });

  static const double _height =
      TdSize.sp64 + TdSize.sp40 + TdSize.sp15 + TdSize.sp6;

  final SleepSession? session;
  final int? score;
  final bool dimmed;

  /// The night has no main session because the user deleted it.
  final bool deleted;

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
                      : TodayCopy.notWorn)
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

class _LoadCard extends StatelessWidget {
  const _LoadCard({
    required this.bars,
    required this.value,
    required this.steps,
    required this.dimmed,
  });

  static const double _height =
      TdSize.sp64 + TdSize.sp40 + TdSize.sp15 + TdSize.sp6;

  final List<double?> bars;
  final double? value;
  final int? steps;
  final bool dimmed;

  /// Bar height per unit of training load, as OpenPencil draws the 7-day strip: the
  /// tallest bar stops at 20 inside the 22 high track.
  static const double _heightPerLoad = 1.6;
  static const double _minHeight = TdSize.sp4;
  static const double _maxHeight = TdSize.sp20;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final heights = [
      for (final bar in bars)
        bar == null
            ? _minHeight
            : (bar * _heightPerLoad).clamp(_minHeight, _maxHeight),
    ];
    final tallest = heights.isEmpty
        ? _minHeight
        : heights.reduce((a, b) => a > b ? a : b);
    final highlighted = heights.indexOf(tallest);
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
            const TodayCaption(TodayCopy.load),
            Icon(TdIcons.trendingUp, size: TdSize.sp13, color: td.acx),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: TdSize.sp4,
          children: [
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
            Text(
              TodayCopy.stepsUnit,
              style: todaySans(
                size: TdSize.fsMicro,
                color: td.mut,
                height: 1.6,
              ),
            ),
          ],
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
                      color:
                          !dimmed && i == highlighted && tallest >= TdSize.sp14
                          ? td.ac
                          : heights[i] >= TdSize.sp11
                          ? td.df
                          : td.dl,
                      borderRadius: BorderRadius.circular(TdSize.rBar),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Text(
          TodayCopy.loadLine(value),
          style: todaySans(size: TdSize.fsTiny, color: td.mut),
        ),
      ],
    );
  }
}
