// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/modules/updates/views/updates_dots.dart';

/// The 30-dot card: a caption, the strip, and an optional tally line.
class UpdatesProgressCard extends StatelessWidget {
  const UpdatesProgressCard({
    super.key,
    required this.caption,
    required this.mode,
    required this.progress,
    this.trailing,
    this.note,
    this.skeleton = false,
  });

  final String caption;
  final UpdateDotsMode mode;
  final double? progress;

  /// The line beside the caption, such as `11 / 18 MB`.
  final String? trailing;

  /// A line under the strip, such as the signed-by check.
  final String? note;

  /// Draws the 160 by 10 placeholder under the strip while a check runs.
  final bool skeleton;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final trailingText = trailing;
    final noteText = note;
    final kinds = updateDotKinds(mode, progress);
    return Container(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp12,
        children: [
          Row(
            children: [
              Expanded(child: _Caption(caption)),
              if (trailingText != null) _Caption(trailingText, bold: true),
            ],
          ),
          Wrap(
            spacing: TdSize.sp8,
            runSpacing: TdSize.sp8,
            children: [for (final kind in kinds) TdDot(kind: kind)],
          ),
          if (skeleton)
            Container(
              width: 160,
              height: 10,
              decoration: BoxDecoration(
                color: colors.well,
                borderRadius: BorderRadius.circular(TdSize.rPill),
              ),
            ),
          if (noteText != null)
            Text(
              noteText,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwRegular,
                color: colors.mut,
                height: 15 / TdSize.fsSm,
              ),
            ),
        ],
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption(this.text, {this.bold = false});

  final String text;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsCaption,
        fontWeight: bold ? TdWeight.fwBold : TdWeight.fwMedium,
        color: context.td.mut,
        letterSpacing: TdSize.lsCaps,
        height: 14 / TdSize.fsCaption,
      ),
    );
  }
}
