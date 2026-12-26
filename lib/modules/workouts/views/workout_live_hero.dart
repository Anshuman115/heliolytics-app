// ignore_for_file: deprecated_member_use

import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_copy.dart';
import 'package:heliolytics/modules/workouts/views/workout_ends_row.dart';

/// The hero card of every live workout: the caption and the heart rate chip,
/// the big number, and the line under it with the hand note beside it.
class WorkoutLiveHero extends StatelessWidget {
  const WorkoutLiveHero({
    super.key,
    required this.caption,
    required this.value,
    this.unit,
    this.ticks = false,
    this.chip,
    this.foot,
    this.note,
    this.short = false,
  });

  final String caption;
  final String value;
  final String? unit;

  /// True for a running clock, whose digits keep one width.
  final bool ticks;
  final Widget? chip;
  final String? foot;
  final String? note;

  /// Draws only the caption and the number, above the open map.
  final bool short;

  static const double _headHeight = 29;
  static const double _numberHeight = 86;
  static const double _footHeight = 28;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final captionText = Text(
      caption,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsCaption,
        fontWeight: TdWeight.fwMedium,
        color: colors.mut,
        letterSpacing: TdSize.lsCaps,
        height: 14 / TdSize.fsCaption,
      ),
    );
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp4,
        children: [
          if (short)
            captionText
          else
            WorkoutEndsRow(
              minHeight: _headHeight,
              start: captionText,
              end: chip,
            ),
          _number(colors),
          if (!short)
            WorkoutEndsRow(
              minHeight: _footHeight,
              start: Text(
                foot ?? '',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwBold,
                  color: colors.mut,
                  letterSpacing: 1,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              end: note == null
                  ? null
                  : TdHandNote(note!, size: TdHandNoteSize.compact),
            ),
        ],
      ),
    );
  }

  Widget _number(TdColors colors) => SizedBox(
    height: _numberHeight,
    // A clock past an hour is wider than the card.
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.bottomLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: TdSize.sp6,
        children: [
          Text(
            value,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsHero,
              fontWeight: TdWeight.fwBold,
              fontFeatures: ticks ? tdTabularFigures : null,
              color: colors.ink,
              letterSpacing: -5,
              height: _numberHeight / TdSize.fsHero,
              leadingDistribution: TextLeadingDistribution.even,
            ),
          ),
          if (unit != null)
            Padding(
              padding: const EdgeInsets.only(bottom: TdSize.sp1),
              child: Text(
                unit!,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwBold,
                  color: colors.mut,
                  height: 17 / TdSize.fsLabel,
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// The live heart rate with its zone.
class WorkoutHeartChip extends StatelessWidget {
  const WorkoutHeartChip(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => DefaultTextStyle.merge(
    style: const TextStyle(fontFeatures: tdTabularFigures),
    child: TdPill(label: text, icon: TdIcons.heart, tone: PillTone.well),
  );
}

/// The chip in place of the heart rate while no reading comes in.
class WorkoutNoHeartChip extends StatelessWidget {
  const WorkoutNoHeartChip({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Semantics(
      label: LiveDistanceCopy.noHeartRate,
      excludeSemantics: true,
      child: DottedBorder(
        options: RoundedRectDottedBorderOptions(
          radius: const Radius.circular(TdSize.rPill),
          dashPattern: const [3.0833, 3.0833],
          strokeWidth: 1,
          color: colors.dim,
          padding: EdgeInsets.zero,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: TdSize.sp10,
            vertical: TdSize.sp6,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: TdSize.sp5,
            children: [
              Icon(TdIcons.heart, size: 14, color: colors.mut),
              Text(
                LiveDistanceCopy.noBpm,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsSm,
                  fontWeight: TdWeight.fwBold,
                  color: colors.mut,
                  height: 15 / TdSize.fsSm,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
