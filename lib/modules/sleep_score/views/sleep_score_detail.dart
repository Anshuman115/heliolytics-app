// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/data/models/sleep_score.dart';
import 'package:heliolytics/modules/sleep_score/controllers/sleep_score_controller.dart';
import 'package:heliolytics/modules/sleep_score/views/sleep_score_copy.dart';
import 'package:heliolytics/modules/sleep_score/views/sleep_score_style.dart';

/// One factor opened: the night's timeline and the scale that rated it.
class SleepScoreDetail extends StatelessWidget {
  const SleepScoreDetail({super.key, required this.controller});

  final SleepScoreController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final factor = controller.detailFactor;
      if (factor == null) return const SizedBox.shrink();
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
          if (factor.key == SleepScoreCopy.awakeKey)
            const TdHandNote(
              SleepScoreCopy.detailNote,
              size: TdHandNoteSize.h3,
            ),
        ],
      );
    });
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
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          TdSize.sp4,
          TdSize.sp6,
          TdSize.sp4,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp6,
          children: [
            ScoreHeroWord(
              value == null
                  ? SleepScoreCopy.dash
                  : SleepScoreCopy.duration(value),
              color: td.ink,
              semanticsLabel: value == null ? SleepScoreCopy.noReading : null,
            ),
            if (rating != null)
              TdPill(
                label: SleepScoreCopy.rating(rating),
                tone: PillTone.accent,
              )
            else
              const SizedBox(height: 27),
          ],
        ),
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
    return Obx(() {
      final td = context.td;
      final main = controller.day.value?.main;
      final wakes = controller.wakeCount;
      final clocks = [
        for (final time in controller.wakeTimes.take(4)) formatChartTime(time),
      ];
      return TdCard(
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp18,
          horizontal: TdSize.sp20,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            MergeSemantics(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: TdSize.sp8,
                children: [
                  Text(
                    SleepScoreCopy.dayCaption(controller.dayKey),
                    style: scoreCaption(context),
                  ),
                  if (wakes != null)
                    Text(
                      SleepScoreCopy.wakeUps(wakes),
                      style: scoreSans(
                        size: TdSize.fsLabel,
                        weight: TdWeight.fwBold,
                        color: td.ink,
                        height: 17 / TdSize.fsLabel,
                      ),
                    ),
                ],
              ),
            ),
            if (controller.dayStatus.value == LoadStatus.loading)
              const TdLoading(child: TdSkeleton(height: _Strip.height))
            else
              _Strip(session: main),
            if (clocks.isNotEmpty)
              Semantics(
                label: SleepScoreCopy.wokeAt(clocks),
                excludeSemantics: true,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: TdSize.sp8,
                  children: [
                    for (final clock in clocks)
                      Text(
                        clock,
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
    });
  }
}

/// The night's known stages, each at its own time from the start of the
/// session to its end. An unknown stage leaves its time blank.
class _Strip extends StatelessWidget {
  const _Strip({required this.session});

  final SleepSession? session;

  static const double height = 34;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final night = session;
    final span = night == null
        ? 0
        : night.endedAt.difference(night.startedAt).inSeconds;
    return SizedBox(
      height: height,
      child: night == null || span <= 0
          ? null
          : LayoutBuilder(
              builder: (context, constraints) {
                double x(DateTime at) =>
                    (at.difference(night.startedAt).inSeconds / span).clamp(
                      0.0,
                      1.0,
                    ) *
                    constraints.maxWidth;
                return Stack(
                  children: [
                    for (final stage in night.stages)
                      if (stage.kind != SleepStageKind.unknown &&
                          x(stage.end) > x(stage.start))
                        Positioned(
                          left: x(stage.start),
                          bottom: 0,
                          width: math.max(1, x(stage.end) - x(stage.start) - 1),
                          height: _height(stage.kind),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: _colour(td, stage.kind),
                              border: stage.kind == SleepStageKind.light
                                  ? Border.all(color: td.df)
                                  : null,
                              borderRadius: BorderRadius.circular(TdSize.rHair),
                            ),
                          ),
                        ),
                  ],
                );
              },
            ),
    );
  }

  static double _height(SleepStageKind kind) => switch (kind) {
    SleepStageKind.light || SleepStageKind.unknown => 12,
    SleepStageKind.rem => 21,
    SleepStageKind.deep || SleepStageKind.awake => height,
  };

  static Color _colour(TdColors td, SleepStageKind kind) => switch (kind) {
    SleepStageKind.light || SleepStageKind.unknown => td.dl,
    SleepStageKind.rem => td.df,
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
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp20,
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
    return MergeSemantics(
      child: Container(
        constraints: const BoxConstraints(minHeight: 34),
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
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: TdSize.sp8,
                children: [
                  Text(
                    SleepScoreCopy.rating(rating),
                    style: scoreSans(
                      size: TdSize.fsBody,
                      weight: selected ? TdWeight.fwBold : TdWeight.fwMedium,
                      color: selected ? td.ink : td.mut,
                      height: 18 / TdSize.fsBody,
                    ),
                  ),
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
            ),
          ],
        ),
      ),
    );
  }
}
