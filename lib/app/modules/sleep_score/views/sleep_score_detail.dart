// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/sleep_score.dart';
import 'package:heliolytics/app/modules/sleep_score/controllers/sleep_score_controller.dart';
import 'package:heliolytics/app/modules/sleep_score/views/sleep_score_copy.dart';
import 'package:heliolytics/app/modules/sleep_score/views/sleep_score_style.dart';

/// One factor opened: the night's timeline and the scale that rated it.
class SleepScoreDetail extends StatelessWidget {
  const SleepScoreDetail({super.key, required this.controller});

  final SleepScoreController controller;

  @override
  Widget build(BuildContext context) {
    final factor = controller.detailFactor;
    if (factor == null) return const SizedBox.shrink();
    final note = controller.note;
    final scale = _scale(factor, controller.awakeThresholds);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _Hero(factor: factor),
        Text(
          SleepScoreCopy.factorLine(factor),
          style: scoreSans(
            size: TdSize.fsBody,
            color: context.td.mut,
            height: 18 / TdSize.fsBody,
          ),
        ),
        _NightCard(controller: controller),
        if (scale != null) _ScaleCard(factor: factor, thresholds: scale),
        if (note != null) TdHandNote(note, size: TdHandNoteSize.h3),
      ],
    );
  }

  /// The staying asleep scale, when the awake bounds arrived.
  SleepScoreAwakeThresholds? _scale(
    SleepScoreFactor factor,
    SleepScoreAwakeThresholds? thresholds,
  ) {
    if (factor.key != SleepScoreCopy.awakeKey) return null;
    if (thresholds == null) return null;
    if (thresholds.helpingMaxMin == null &&
        thresholds.onTrackMaxMin == null &&
        thresholds.holdingBackMaxMin == null) {
      return null;
    }
    return thresholds;
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.factor});

  final SleepScoreFactor factor;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final value = factor.value;
    final rating = factor.rating;
    return Padding(
      padding: const EdgeInsets.fromLTRB(TdSize.sp4, TdSize.sp6, TdSize.sp4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp6,
        children: [
          SizedBox(
            height: TdSize.fsHero,
            child: Text(
              value == null
                  ? SleepScoreCopy.dash
                  : SleepScoreCopy.duration(value),
              style: scoreSans(
                size: TdSize.fsHero,
                weight: TdWeight.fwBold,
                color: td.ink,
                height: 1,
                letterSpacing: -3.5,
              ),
            ),
          ),
          SizedBox(
            height: 27,
            child: Row(
              children: [
                if (rating != null)
                  TdPill(
                    label: SleepScoreCopy.rating(rating),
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

/// The night the factor came from: its date, how often it woke, the stage
/// strip and the wake times under it.
class _NightCard extends StatelessWidget {
  const _NightCard({required this.controller});

  final SleepScoreController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final main = controller.day.value?.main;
    final wakes = controller.wakeCount;
    final stages = main?.stages ?? const <SleepStagePoint>[];
    final times = controller.wakeTimes.take(4).toList();
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                SleepScoreCopy.dayCaption(controller.dayKey),
                style: scoreCaption(context),
              ),
              if (wakes != null)
                Text(
                  SleepScoreCopy.woke(wakes),
                  style: scoreSans(
                    size: TdSize.fsLabel,
                    weight: TdWeight.fwBold,
                    color: td.ink,
                    height: 17 / TdSize.fsLabel,
                  ),
                ),
            ],
          ),
          _Strip(stages: stages),
          if (times.isNotEmpty)
            SizedBox(
              height: 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final time in times)
                    Text(
                      SleepScoreCopy.clock(time),
                      style: scoreSans(
                        size: TdSize.fsCaption,
                        color: td.mut,
                        height: 14 / TdSize.fsCaption,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Strip extends StatelessWidget {
  const _Strip({required this.stages});

  final List<SleepStagePoint> stages;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final bars = [
      for (final stage in stages)
        if (stage.end.difference(stage.start).inMinutes > 0) stage,
    ];
    return SizedBox(
      height: 34,
      child: Row(
        spacing: TdSize.sp2,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final stage in bars)
            Expanded(
              flex: stage.end.difference(stage.start).inMinutes,
              child: Container(
                height: _height(stage.kind),
                decoration: BoxDecoration(
                  color: _colour(td, stage.kind),
                  borderRadius: BorderRadius.circular(TdSize.rHair),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static double _height(SleepStageKind kind) => switch (kind) {
    SleepStageKind.light => 12,
    SleepStageKind.rem => 21,
    SleepStageKind.deep || SleepStageKind.awake => 34,
    SleepStageKind.unknown => 21,
  };

  static Color _colour(TdColors td, SleepStageKind kind) => switch (kind) {
    SleepStageKind.light => td.dl,
    SleepStageKind.rem || SleepStageKind.unknown => td.df,
    SleepStageKind.deep => td.dg,
    SleepStageKind.awake => td.ac,
  };
}

class _ScaleCard extends StatelessWidget {
  const _ScaleCard({required this.factor, required this.thresholds});

  final SleepScoreFactor factor;
  final SleepScoreAwakeThresholds thresholds;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp4,
        children: [
          Text(
            SleepScoreCopy.awakeAfterSleepCaption,
            style: scoreCaption(context),
          ),
          for (final rating in SleepFactorRating.values)
            _Rung(
              rating: rating,
              selected: factor.rating == rating,
              range: SleepScoreCopy.rung(rating, thresholds),
            ),
        ],
      ),
    );
  }
}

class _Rung extends StatelessWidget {
  const _Rung({
    required this.rating,
    required this.selected,
    required this.range,
  });

  final SleepFactorRating rating;
  final bool selected;
  final String range;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp8,
        horizontal: TdSize.sp10,
      ),
      decoration: BoxDecoration(
        color: selected ? td.well : null,
        borderRadius: BorderRadius.circular(TdSize.rTile),
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          ScoreRatingDots(filled: SleepScoreCopy.ratingDots(rating)),
          Flexible(
            child: Text(
              SleepScoreCopy.rating(rating),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: scoreSans(
                size: TdSize.fsBody,
                weight: selected ? TdWeight.fwBold : TdWeight.fwMedium,
                color: selected ? td.ink : td.mut,
                height: 18 / TdSize.fsBody,
              ),
            ),
          ),
          const Spacer(),
          Text(
            range,
            style: scoreSans(
              size: TdSize.fsSm,
              color: td.mut,
              height: 15 / TdSize.fsSm,
            ),
          ),
        ],
      ),
    );
  }
}
