// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/data/models/sleep_score.dart';
import 'package:heliolytics/modules/sleep_score/views/sleep_score_copy.dart';

/// The sans style the What shaped the score screen draws its text with.
TextStyle scoreSans({
  required double size,
  required Color color,
  FontWeight weight = TdWeight.fwRegular,
  double? height,
  double? letterSpacing,
}) => TextStyle(
  fontFamily: TdFont.fontSans,
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
  letterSpacing: letterSpacing,
);

/// The small caps heading OpenPencil puts on top of a card.
TextStyle scoreCaption(BuildContext context) => scoreSans(
  size: TdSize.fsCaption,
  weight: TdWeight.fwMedium,
  color: context.td.mut,
  letterSpacing: TdSize.lsCaps,
  height: 14 / TdSize.fsCaption,
);

/// The page's big number, shrunk to the width when it is long, such as
/// `10h 00m`.
class ScoreHeroWord extends StatelessWidget {
  const ScoreHeroWord(
    this.word, {
    super.key,
    required this.color,
    this.semanticsLabel,
  });

  final String word;
  final Color color;

  /// What a screen reader says in place of [word].
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        word,
        semanticsLabel: semanticsLabel,
        maxLines: 1,
        softWrap: false,
        style: scoreSans(
          size: TdSize.fsHero,
          weight: TdWeight.fwBold,
          color: color,
          height: 1,
          letterSpacing: -3.5,
        ),
      ),
    );
  }
}

/// A factor's rating, shrunk to the width when large text makes it longer.
class ScoreRatingPill extends StatelessWidget {
  const ScoreRatingPill(this.rating, {super.key});

  final SleepFactorRating rating;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: TdPill(
      label: SleepScoreCopy.rating(rating),
      tone: rating == SleepFactorRating.onTrack
          ? PillTone.well
          : PillTone.accent,
    ),
  );
}

/// The four-dot rating scale: filled dots in `dg`, empty dots in `well`.
class ScoreRatingDots extends StatelessWidget {
  const ScoreRatingDots({super.key, required this.filled});

  final int filled;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: TdSize.sp4,
      children: [
        for (var index = 0; index < 4; index++)
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: index < filled ? td.dg : td.well,
            ),
          ),
      ],
    );
  }
}
