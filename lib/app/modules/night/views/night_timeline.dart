// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/app/modules/night/views/night_copy.dart';
import 'package:heliolytics/app/modules/night/views/night_style.dart';

/// The night's stage timeline: one lane per stage, the four clock labels, and
/// the note that says a cut timeline ends early.
class NightTimeline extends StatelessWidget {
  const NightTimeline({super.key, required this.controller});

  final NightController controller;

  static const double trackHeight = 128;
  static const double _barHeight = 22;

  /// The lane tops of the four stage rows, awake first.
  static const Map<SleepStageKind, double> _laneTops = {
    SleepStageKind.awake: 8,
    SleepStageKind.rem: 38,
    SleepStageKind.light: 68,
    SleepStageKind.deep: 98,
  };

  @override
  Widget build(BuildContext context) {
    final state = controller.pageState;
    final noTimeline = state == NightPageState.noTimeline;
    return NightCard(
      gap: TdSize.sp8,
      children: [
        Text(NightCopy.cycle, style: nightCaption(context)),
        if (noTimeline) ...[
          const NightDashes(
            count: 10,
            height: 6,
            radius: TdSize.rBarLg,
            gap: TdSize.sp4,
          ),
          SizedBox(
            width: 110,
            height: 96,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                NightCopy.noTimeline,
                style: nightSans(
                  size: TdSize.fsLabel,
                  color: context.td.dim,
                  height: 17 / TdSize.fsLabel,
                ),
              ),
            ),
          ),
        ] else ...[
          SizedBox(
            height: trackHeight,
            child: _Track(bars: controller.bars),
          ),
          _Clocks(times: controller.clockTimes),
          if (state == NightPageState.cutTimeline)
            _CutNote(at: controller.timelineEnd),
        ],
      ],
    );
  }
}

class _Track extends StatelessWidget {
  const _Track({required this.bars});

  final List<NightBar> bars;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return Stack(
          children: [
            for (final bar in bars)
              Positioned(
                left: bar.left * width,
                top: NightTimeline._laneTops[bar.kind] ?? 8,
                width: (bar.width * width - 1).clamp(1.0, width),
                height: NightTimeline._barHeight,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: _barColor(colors, bar.kind),
                    borderRadius: BorderRadius.circular(TdSize.rXs),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  static Color _barColor(TdColors colors, SleepStageKind kind) =>
      switch (kind) {
        SleepStageKind.awake => colors.ac,
        SleepStageKind.rem => colors.df,
        SleepStageKind.light => colors.dl,
        SleepStageKind.deep => colors.dg,
        SleepStageKind.unknown => colors.dl,
      };
}

/// The four clock labels under the timeline: start, two thirds, end.
class _Clocks extends StatelessWidget {
  const _Clocks({required this.times});

  final List<DateTime> times;

  /// OpenPencil places the two middle labels at these fractions of the row, not at
  /// the data's thirds, so the row keeps its rhythm for every night.
  static const double _second = 86.5;
  static const double _third = 171.5;

  @override
  Widget build(BuildContext context) {
    final style = nightSans(
      size: TdSize.fsXs,
      color: context.td.dim,
      height: 13 / TdSize.fsXs,
    );
    if (times.length < 4) return const SizedBox(height: 13);
    return SizedBox(
      height: 13,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            child: Text(formatChartTime(times[0]), style: style),
          ),
          Positioned(
            left: _second,
            top: 0,
            child: Text(formatChartTime(times[1]), style: style),
          ),
          Positioned(
            left: _third,
            top: 0,
            child: Text(formatChartTime(times[2]), style: style),
          ),
          Positioned(
            right: 0,
            top: 0,
            child: Text(formatChartTime(times[3]), style: style),
          ),
        ],
      ),
    );
  }
}

class _CutNote extends StatelessWidget {
  const _CutNote({required this.at});

  final DateTime? at;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final end = at;
    return Padding(
      padding: const EdgeInsets.fromLTRB(TdSize.sp2, 0, 0, 0),
      child: SizedBox(
        height: 16,
        child: Row(
          spacing: TdSize.sp6,
          children: [
            Icon(TdIcons.triangleAlert, size: TdSize.sp14, color: colors.acx),
            Text(
              end == null
                  ? NightCopy.dash
                  : NightCopy.timelineEnds(formatChartTime(end)),
              style: nightSans(
                size: TdSize.fsCaption,
                color: colors.mut,
                height: 14 / TdSize.fsCaption,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
