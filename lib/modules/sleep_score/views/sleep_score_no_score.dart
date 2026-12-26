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

/// A night with no score: the missing score, a line that says only what the
/// server confirmed, and the factors. A trimmed night names the edit and keeps
/// the Adjust times and Delete actions.
class SleepScoreNoScore extends StatelessWidget {
  const SleepScoreNoScore({super.key, required this.controller});

  final SleepScoreController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final edited = controller.pageState == SleepScorePageState.editedNoScore;
      final factors = controller.factors.isEmpty
          ? _emptyFactors
          : controller.factors;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          _Hero(
            title: edited
                ? SleepScoreCopy.editedNightTitle
                : controller.nightKnown
                ? SleepScoreCopy.noScoreThisNight
                : controller.nightAbsent
                ? SleepScoreCopy.noNightSleep
                : SleepScoreCopy.noScore,
            showPill: !edited && controller.nightAbsent,
          ),
          _Factors(
            factors: factors,
            missing: controller.nightAbsent
                ? SleepScoreCopy.noNightFound
                : SleepScoreCopy.noReading,
          ),
          if (edited) ...[
            const TdHandNote(SleepScoreCopy.editedNightBody),
            SleepScoreActions(controller: controller),
          ],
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
  const _Hero({required this.title, required this.showPill});

  final String title;

  /// Adds the No score pill, for a title that does not say it itself.
  final bool showPill;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Padding(
      padding: const EdgeInsets.fromLTRB(TdSize.sp4, TdSize.sp6, TdSize.sp4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp6,
        children: [
          ScoreHeroWord(
            SleepScoreCopy.dash,
            color: td.dim,
            semanticsLabel: SleepScoreCopy.scoreSpoken(null),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 27),
            child: Wrap(
              spacing: TdSize.sp10,
              runSpacing: TdSize.sp4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  title,
                  style: scoreSans(
                    size: TdSize.fsBody,
                    color: td.mut,
                    height: 18 / TdSize.fsBody,
                  ),
                ),
                if (showPill)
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
  const _Factors({required this.factors, required this.missing});

  final List<SleepScoreFactor> factors;

  /// The line under a factor with no value.
  final String missing;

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
          for (final factor in factors)
            _Factor(factor: factor, missing: missing),
        ],
      ),
    );
  }
}

class _Factor extends StatelessWidget {
  const _Factor({required this.factor, required this.missing});

  final SleepScoreFactor factor;
  final String missing;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final rating = factor.rating;
    final value = factor.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: TdSize.sp8,
          runSpacing: TdSize.sp4,
          children: [
            Text(
              factor.label ?? '',
              style: scoreSans(
                size: TdSize.fsBodyLg,
                weight: TdWeight.fwBold,
                color: td.dim,
                height: 19 / TdSize.fsBodyLg,
              ),
            ),
            if (rating == null)
              TdPill(
                label: SleepScoreCopy.noRating,
                tone: PillTone.well,
                labelColor: td.mut,
              )
            else
              ScoreRatingPill(rating),
          ],
        ),
        Text(
          value == null ? missing : SleepScoreCopy.factorValue(factor),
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
