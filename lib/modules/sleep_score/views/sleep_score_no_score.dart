// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/data/models/sleep_score.dart';
import 'package:heliolytics/modules/sleep_score/controllers/sleep_score_controller.dart';
import 'package:heliolytics/modules/sleep_score/views/sleep_score_actions.dart';
import 'package:heliolytics/modules/sleep_score/views/sleep_score_copy.dart';
import 'package:heliolytics/modules/sleep_score/views/sleep_score_style.dart';

/// A night with no score: the missing score, the factors and a line that says
/// why. A night the strap never recorded keeps the server's hand note that asks
/// for tonight. A trimmed night names the edit and keeps the Adjust times and
/// Delete actions.
class SleepScoreNoScore extends StatelessWidget {
  const SleepScoreNoScore({super.key, required this.controller});

  final SleepScoreController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final edited = controller.pageState == SleepScorePageState.editedNoScore;
      final note = controller.note;
      final factors = controller.factors.isEmpty
          ? _emptyFactors
          : controller.factors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          _Hero(edited: edited),
          _Factors(factors: factors),
          if (edited)
            const TdHandNote(SleepScoreCopy.editedNightBody)
          else if (note != null)
            TdHandNote(note),
          if (edited) SleepScoreActions(controller: controller),
        ],
      );
    });
  }

  static const List<SleepScoreFactor> _emptyFactors = [
    SleepScoreFactor(
      key: SleepScoreCopy.asleepKey,
      label: SleepScoreCopy.asleepLabel,
    ),
    SleepScoreFactor(
      key: SleepScoreCopy.awakeKey,
      label: SleepScoreCopy.awakeLabel,
    ),
  ];
}

class _Hero extends StatelessWidget {
  const _Hero({required this.edited});

  /// True for a trimmed night: its own title, and no pill repeating it.
  final bool edited;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Padding(
      padding: const EdgeInsets.fromLTRB(TdSize.sp4, TdSize.sp6, TdSize.sp4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp6,
        children: [
          SizedBox(
            height: TdSize.fsHero,
            child: Text(
              SleepScoreCopy.dash,
              style: scoreSans(
                size: TdSize.fsHero,
                weight: TdWeight.fwBold,
                color: td.dim,
                height: 1,
                letterSpacing: -3.5,
              ),
            ),
          ),
          SizedBox(
            height: 27,
            child: Row(
              spacing: TdSize.sp10,
              children: [
                Flexible(
                  child: Text(
                    edited
                        ? SleepScoreCopy.editedNightTitle
                        : SleepScoreCopy.strapNotWorn,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: scoreSans(
                      size: TdSize.fsBody,
                      color: td.mut,
                      height: 18 / TdSize.fsBody,
                    ),
                  ),
                ),
                if (!edited)
                  const TdPill(
                    label: SleepScoreCopy.noScore,
                    tone: PillTone.accent,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Factors extends StatelessWidget {
  const _Factors({required this.factors});

  final List<SleepScoreFactor> factors;

  @override
  Widget build(BuildContext context) {
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp14,
        children: [
          Text(SleepScoreCopy.whatShapedIt, style: scoreCaption(context)),
          for (final factor in factors) _Factor(factor: factor),
        ],
      ),
    );
  }
}

class _Factor extends StatelessWidget {
  const _Factor({required this.factor});

  final SleepScoreFactor factor;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final rating = factor.rating;
    final value = factor.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        SizedBox(
          height: 27,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  factor.label ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: scoreSans(
                    size: TdSize.fsBodyLg,
                    weight: TdWeight.fwBold,
                    color: td.dim,
                    height: 19 / TdSize.fsBodyLg,
                  ),
                ),
              ),
              if (rating == null)
                TdPill(
                  label: SleepScoreCopy.noRating,
                  tone: PillTone.well,
                  labelColor: td.mut,
                )
              else
                TdPill(
                  label: SleepScoreCopy.rating(rating),
                  tone: rating == SleepFactorRating.onTrack
                      ? PillTone.well
                      : PillTone.accent,
                ),
            ],
          ),
        ),
        Text(
          value == null
              ? SleepScoreCopy.noNightFound
              : SleepScoreCopy.factorValue(factor),
          style: scoreSans(
            size: TdSize.fsLabel,
            color: td.mut,
            height: 17 / TdSize.fsLabel,
          ),
        ),
        if (value == null) const _DashedBar(),
      ],
    );
  }
}

/// The dashed empty meter OpenPencil draws under a factor with no night.
class _DashedBar extends StatelessWidget {
  const _DashedBar();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 10,
      child: TdDashed(
        color: context.td.line,
        radius: 5,
        strokeWidth: 1.5,
        dash: 6,
        gap: 4,
      ),
    );
  }
}
