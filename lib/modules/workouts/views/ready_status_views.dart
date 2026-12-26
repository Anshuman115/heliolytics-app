// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/modules/workouts/views/ready_copy.dart';
import 'package:heliolytics/modules/workouts/views/workout_ends_row.dart';

/// The grey LAST TIME card shown while the first load runs.
class ReadyLastTimeSkeleton extends StatelessWidget {
  const ReadyLastTimeSkeleton({super.key});

  /// As tall as the tile it stands in for.
  static const Widget _tile = TdSkeleton(height: 57, radius: TdSize.rTile);

  @override
  Widget build(BuildContext context) {
    return TdLoading(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: TdSize.sp4),
            child: Text(ReadyCopy.lastTime, style: _captionStyle(context.td)),
          ),
          const Row(
            spacing: TdSize.sp8,
            children: [
              Expanded(child: _tile),
              Expanded(child: _tile),
              Expanded(child: _tile),
            ],
          ),
        ],
      ),
    );
  }
}

/// The LAST TIME card when the load failed: labels with dashed empty values.
class ReadyMissingLastTime extends StatelessWidget {
  const ReadyMissingLastTime({super.key, required this.labels});

  /// The figures that did not load.
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final tiles = [
      for (final label in labels)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            TdSize.sp10,
            TdSize.sp9,
            TdSize.sp10,
            TdSize.sp10,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: _missingStyle(colors)),
              const SizedBox(height: TdSize.sp6),
              const _DashedBox(width: 44, height: 14),
            ],
          ),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: TdSize.sp4),
          child: WorkoutEndsRow(
            start: Text(ReadyCopy.lastTime, style: _captionStyle(colors)),
            end: Text(ReadyCopy.notLoaded, style: _captionStyle(colors)),
          ),
        ),
        if (tdLargeText(context))
          ...tiles
        else
          Row(
            spacing: TdSize.sp8,
            children: [for (final tile in tiles) Expanded(child: tile)],
          ),
      ],
    );
  }
}

class _DashedBox extends StatelessWidget {
  const _DashedBox({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: TdDashed(
        color: context.td.dim,
        radius: TdSize.rXs,
        dash: 4,
        gap: 3,
      ),
    );
  }
}

TextStyle _captionStyle(TdColors colors) => TextStyle(
  fontFamily: TdFont.fontSans,
  fontSize: TdSize.fsCaption,
  fontWeight: TdWeight.fwMedium,
  color: colors.mut,
  letterSpacing: TdSize.lsCaps,
  height: 14 / TdSize.fsCaption,
);

TextStyle _missingStyle(TdColors colors) => TextStyle(
  fontFamily: TdFont.fontSans,
  fontSize: TdSize.fsCaption,
  fontWeight: TdWeight.fwRegular,
  color: colors.dim,
  height: 14 / TdSize.fsCaption,
);
