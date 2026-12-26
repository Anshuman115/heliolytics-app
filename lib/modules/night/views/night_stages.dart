// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/modules/night/views/night_copy.dart';
import 'package:heliolytics/modules/night/views/night_style.dart';

/// The minutes spent in each stage, as a label, a share of the longest stage
/// and the duration, in the timeline's lane order.
class NightStages extends StatelessWidget {
  const NightStages({super.key, required this.controller});

  final NightController controller;

  static const double _trackHeight = 10;

  /// The room a duration takes at the normal text size.
  static const double _valueWidth = 58;

  /// A track shorter than this tells nothing, so it moves under its label.
  static const double _minTrack = 72;

  @override
  Widget build(BuildContext context) {
    final longest = controller.maxStageMins;
    final valueWidth = _valueWidth * nightTextScale(context);
    final stacked =
        nightCardWidth(context) -
            nightLaneGutter(context) -
            TdSize.sp18 -
            valueWidth <
        _minTrack;
    final rows = [
      (NightCopy.awake, controller.awakeMins, SleepStageKind.awake),
      (NightCopy.rem, controller.remMins, SleepStageKind.rem),
      (NightCopy.light, controller.lightMins, SleepStageKind.light),
      (NightCopy.deep, controller.deepMins, SleepStageKind.deep),
    ];
    return NightCard(
      gap: stacked ? TdSize.sp8 : TdSize.sp4,
      children: [
        Text(NightCopy.stages, style: nightCaption(context)),
        for (final (label, mins, kind) in rows)
          _Row(
            label: label,
            mins: mins,
            kind: kind,
            // A stage without minutes has no share; one with none has no fill.
            share: longest == null || longest <= 0 ? 0 : (mins ?? 0) / longest,
            valueWidth: valueWidth,
            stacked: stacked,
          ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.mins,
    required this.kind,
    required this.share,
    required this.valueWidth,
    required this.stacked,
  });

  final String label;
  final int? mins;
  final SleepStageKind kind;
  final double share;
  final double valueWidth;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final name = Text(
      label,
      maxLines: 1,
      softWrap: false,
      style: nightSans(
        size: TdSize.fsLabel,
        color: colors.mut,
        height: 17 / TdSize.fsLabel,
      ),
    );
    final value = Text(
      NightCopy.duration(mins),
      semanticsLabel: mins == null ? NightCopy.notRecorded : null,
      maxLines: 1,
      softWrap: false,
      textAlign: TextAlign.end,
      style: nightSans(
        size: TdSize.fsLabel,
        weight: TdWeight.fwBold,
        color: colors.ink,
        height: 17 / TdSize.fsLabel,
      ),
    );
    final track = SizedBox(
      height: NightStages._trackHeight,
      child: share <= 0
          ? null
          : FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: share,
              child: DecoratedBox(
                decoration: nightStageFill(colors, kind, radius: TdSize.rPill),
              ),
            ),
    );
    return MergeSemantics(
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp2,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [name, value],
                ),
                track,
              ],
            )
          : Row(
              children: [
                SizedBox(width: nightLaneGutter(context), child: name),
                Expanded(child: track),
                const SizedBox(width: TdSize.sp18),
                SizedBox(width: valueWidth, child: value),
              ],
            ),
    );
  }
}
