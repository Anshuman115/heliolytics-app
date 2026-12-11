// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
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
  });

  final TodayController controller;

  /// Draws the pair for a day the page cannot vouch for: the numbers keep
  /// their place and lose their ink.
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: TdSize.sp8,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _SleepCard(
            session: controller.mainSleep,
            score: controller.sleepScore,
            dimmed: dimmed,
          ),
        ),
        Expanded(
          child: _LoadCard(
            bars: controller.loadBars,
            value: controller.trainingLoad,
            steps: controller.steps,
            dimmed: dimmed,
          ),
        ),
      ],
    );
  }
}

class _SleepCard extends StatelessWidget {
  const _SleepCard({
    required this.session,
    required this.score,
    required this.dimmed,
  });

  static const double _height = TdSize.sp64 + TdSize.sp40 + TdSize.sp6;

  final SleepSession? session;
  final int? score;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final night = session;
    return TodayCard(
      height: _height,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp11,
        horizontal: TdSize.sp12,
      ),
      spaceBetween: true,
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
        Text(
          night == null
              ? TodayCopy.notWorn
              : TodayCopy.sleepDuration(night.totalMins),
          style: todaySans(
            size: TdSize.fsH3,
            weight: TdWeight.fwBold,
            color: dimmed ? td.dim : td.ink,
            letterSpacing: -0.6,
            height: 1,
          ),
        ),
        if (night != null)
          _StageStrip(session: night)
        else
          SizedBox(
            height: TdSize.sp7,
            child: Row(
              spacing: TdSize.sp5,
              children: [
                for (var index = 0; index < 6; index++)
                  const TodaySkeletonBar(
                    width: TdSize.sp10,
                    height: TdSize.sp7,
                  ),
              ],
            ),
          ),
        Text(
          night == null
              ? TodayCopy.noSession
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

/// The four stage blocks of the night, in Pen's light, rem, deep, awake order.
class _StageStrip extends StatelessWidget {
  const _StageStrip({required this.session});

  final SleepSession session;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final stages = [
      (session.lightMins, td.dl, TdSize.sp6),
      (session.remMins, td.df, TdSize.sp10),
      (session.deepMins, td.dg, TdSize.sp16),
      (session.wakeMins, td.ac, TdSize.sp16),
    ];
    return SizedBox(
      height: TdSize.sp16,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: TdSize.sp2,
        children: [
          for (final (mins, color, height) in stages)
            Expanded(
              flex: mins <= 0 ? 1 : mins,
              child: Container(
                height: height,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(TdSize.rHair),
                ),
              ),
            ),
        ],
      ),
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

  static const double _height = TdSize.sp64 + TdSize.sp40 + TdSize.sp6;

  final List<double?> bars;
  final double? value;
  final int? steps;
  final bool dimmed;

  /// Bar height per unit of training load, as Pen draws the 7-day strip: the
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
      height: _height,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp11,
        horizontal: TdSize.sp12,
      ),
      spaceBetween: true,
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
              TodayCopy.loadValue(value),
              style: todaySans(
                size: TdSize.fsH3,
                weight: TdWeight.fwBold,
                color: dimmed ? td.dim : td.ink,
                letterSpacing: -0.6,
                height: 1,
              ),
            ),
            Text(
              TodayCopy.trimp,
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
                      color: !dimmed &&
                              i == highlighted &&
                              tallest >= TdSize.sp14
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
          TodayCopy.steps(steps),
          style: todaySans(size: TdSize.fsTiny, color: td.mut),
        ),
      ],
    );
  }
}
