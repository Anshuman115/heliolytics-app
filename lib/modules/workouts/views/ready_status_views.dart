// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/modules/workouts/views/ready_copy.dart';

/// The grey LAST TIME card shown while the first load runs.
class ReadyLastTimeSkeleton extends StatelessWidget {
  const ReadyLastTimeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        SizedBox(
          height: 14,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: TdSize.sp4),
              child: Text(ReadyCopy.lastTime, style: _captionStyle(colors)),
            ),
          ),
        ),
        SizedBox(
          height: 52,
          child: Row(
            spacing: TdSize.sp8,
            children: [
              for (var index = 0; index < 3; index++)
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: colors.well,
                      borderRadius: BorderRadius.circular(TdSize.rTile),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        SizedBox(
          height: 14,
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: TdSize.sp4),
                  child: Text(ReadyCopy.lastTime, style: _captionStyle(colors)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: TdSize.sp4),
                child: Text(ReadyCopy.notLoaded, style: _captionStyle(colors)),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 53,
          child: Row(
            spacing: TdSize.sp8,
            children: [
              for (final label in labels)
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(
                      TdSize.sp10,
                      TdSize.sp9,
                      TdSize.sp10,
                      0,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(TdSize.rTile),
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
                ),
            ],
          ),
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
