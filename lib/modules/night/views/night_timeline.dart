// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/widgets/chart_clocks.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/modules/night/views/night_copy.dart';
import 'package:heliolytics/modules/night/views/night_style.dart';

/// The night's stage timeline over the whole session: one named lane per
/// stage and the clock labels. A cut timeline marks where its stages stop, and
/// a night without stages keeps its two clocks under an empty track.
class NightTimeline extends StatelessWidget {
  const NightTimeline({super.key, required this.controller});

  final NightController controller;

  @override
  Widget build(BuildContext context) {
    final times = controller.clockTimes;
    final spoken = times.isEmpty
        ? NightCopy.cycle
        : NightCopy.cycleSpoken(
            formatChartTime(times.first),
            formatChartTime(times.last),
          );
    if (controller.pageState == NightPageState.noTimeline) {
      return NightCard(
        children: [
          Semantics(
            container: true,
            excludeSemantics: true,
            label: NightCopy.spoken(spoken, NightCopy.noStages),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp8,
              children: [
                Text(NightCopy.cycle, style: nightCaption(context)),
                Container(
                  constraints: const BoxConstraints(minHeight: 56),
                  alignment: Alignment.center,
                  child: Text(
                    NightCopy.noStages,
                    textAlign: TextAlign.center,
                    style: nightSans(
                      size: TdSize.fsLabel,
                      color: context.td.mut,
                      height: 17 / TdSize.fsLabel,
                    ),
                  ),
                ),
                const NightDashes(
                  count: 10,
                  height: 6,
                  radius: TdSize.rBarLg,
                  gap: TdSize.sp4,
                ),
                if (times.isNotEmpty)
                  ChartClocks(times: [times.first, times.last]),
              ],
            ),
          ),
        ],
      );
    }
    final gutter = nightLaneGutter(context);
    final until = controller.stagesUntil;
    return NightCard(
      gap: TdSize.sp8,
      children: [
        // The timeline is read as one line, so its lane names do not repeat
        // the stage totals below.
        Semantics(
          container: true,
          excludeSemantics: true,
          label: spoken,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp8,
            children: [
              Text(NightCopy.cycle, style: nightCaption(context)),
              _Lanes(
                bars: controller.bars,
                gutter: gutter,
                until: controller.stagesUntilShare,
              ),
              Padding(
                padding: EdgeInsets.only(left: gutter),
                child: ChartClocks(times: times),
              ),
            ],
          ),
        ),
        if (until != null) _CutNote(at: until),
      ],
    );
  }
}

/// The four lanes, awake first, with their names in [gutter].
class _Lanes extends StatelessWidget {
  const _Lanes({required this.bars, required this.gutter, this.until});

  final List<NightBar> bars;

  /// The room for the lane names.
  final double gutter;

  /// Where the recorded stages stop, as a share of the session; a line across
  /// the lanes marks it. Null on a whole timeline.
  final double? until;

  static const double _top = 8;
  static const double _pitch = 30;
  static const double _barHeight = 22;

  /// How far the end line reaches past the bars, above and below.
  static const double _lineReach = 4;

  static const List<(SleepStageKind, String)> _lanes = [
    (SleepStageKind.awake, NightCopy.awake),
    (SleepStageKind.rem, NightCopy.rem),
    (SleepStageKind.light, NightCopy.light),
    (SleepStageKind.deep, NightCopy.deep),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final line = 17 * nightTextScale(context);
    final pitch = math.max(_pitch, line + TdSize.sp6);
    double barTop(int lane) => _top + lane * pitch;
    final until = this.until;
    return SizedBox(
      height: _top + _lanes.length * pitch,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth - gutter;
          return Stack(
            children: [
              for (final (lane, (kind, name)) in _lanes.indexed) ...[
                Positioned(
                  left: 0,
                  top: barTop(lane) + (_barHeight - line) / 2,
                  child: Text(
                    name,
                    maxLines: 1,
                    softWrap: false,
                    style: nightSans(
                      size: TdSize.fsLabel,
                      color: colors.mut,
                      height: 17 / TdSize.fsLabel,
                    ),
                  ),
                ),
                for (final bar in bars)
                  if (bar.kind == kind)
                    Positioned(
                      left: gutter + bar.left * width,
                      top: barTop(lane),
                      width: math.max(1, bar.width * width - 1),
                      height: _barHeight,
                      child: DecoratedBox(
                        decoration: nightStageFill(
                          colors,
                          kind,
                          radius: TdSize.rXs,
                        ),
                      ),
                    ),
              ],
              if (until != null)
                Positioned(
                  left: gutter + math.min(until * width, width - 1),
                  top: _top - _lineReach,
                  width: 1,
                  height:
                      (_lanes.length - 1) * pitch + _barHeight + _lineReach * 2,
                  child: ColoredBox(color: colors.df),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _CutNote extends StatelessWidget {
  const _CutNote({required this.at});

  final DateTime at;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 16),
      child: Row(
        spacing: TdSize.sp6,
        children: [
          Icon(TdIcons.triangleAlert, size: TdSize.sp14, color: colors.acx),
          Expanded(
            child: Text(
              NightCopy.stagesUntil(formatChartTime(at)),
              style: nightSans(
                size: TdSize.fsCaption,
                color: colors.mut,
                height: 14 / TdSize.fsCaption,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
