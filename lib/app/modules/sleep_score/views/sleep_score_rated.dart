// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/sleep_score.dart';
import 'package:heliolytics/app/modules/sleep_score/controllers/sleep_score_controller.dart';
import 'package:heliolytics/app/modules/sleep_score/views/sleep_score_copy.dart';
import 'package:heliolytics/app/modules/sleep_score/views/sleep_score_style.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The night that has a score: the hero, the factors card, the hand note and
/// the two night actions.
class SleepScoreRated extends StatelessWidget {
  const SleepScoreRated({super.key, required this.controller});

  final SleepScoreController controller;

  @override
  Widget build(BuildContext context) {
    final note = controller.note;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _Hero(
          word: (controller.score.value?.score ?? 0).toString(),
          band: controller.band,
          day: SleepScoreCopy.day(controller.dayKey),
        ),
        _FactorsCard(controller: controller),
        if (note != null) TdHandNote(note),
        _Actions(controller: controller),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.word, required this.band, required this.day});

  final String word;
  final ReadinessBand? band;
  final String day;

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
            child: Row(
              spacing: TdSize.sp12,
              children: [
                Flexible(
                  child: Text(
                    word,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: scoreSans(
                      size: TdSize.fsHero,
                      weight: TdWeight.fwBold,
                      color: td.ink,
                      height: 1,
                      letterSpacing: -3.5,
                    ),
                  ),
                ),
                if (band != null)
                  TdPill(
                    label: SleepScoreCopy.band(band!),
                    tone: PillTone.accent,
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 18,
            child: Text(
              day,
              style: scoreSans(
                size: TdSize.fsBody,
                color: td.mut,
                height: 18 / TdSize.fsBody,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FactorsCard extends StatelessWidget {
  const _FactorsCard({required this.controller});

  final SleepScoreController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final factors = controller.factors;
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
        spacing: TdSize.sp14,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(SleepScoreCopy.whatShapedIt, style: scoreCaption(context)),
              Flexible(
                child: Text(
                  SleepScoreCopy.day(controller.dayKey),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: scoreSans(
                    size: TdSize.fsLabel,
                    color: td.mut,
                    height: 17 / TdSize.fsLabel,
                  ),
                ),
              ),
            ],
          ),
          for (var index = 0; index < factors.length; index++) ...[
            if (index > 0) Container(height: 1, color: td.line),
            _Factor(factor: factors[index], controller: controller),
          ],
        ],
      ),
    );
  }
}

class _Factor extends StatelessWidget {
  const _Factor({required this.factor, required this.controller});

  final SleepScoreFactor factor;
  final SleepScoreController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final rating = factor.rating;
    final meter = _MeterSpec.of(factor, controller.awakeThresholds);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => controller.openDetail(factor.key),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          SizedBox(
            height: 25,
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
                      color: td.ink,
                      height: 19 / TdSize.fsBodyLg,
                    ),
                  ),
                ),
                if (rating != null)
                  TdPill(
                    label: SleepScoreCopy.rating(rating),
                    tone: rating == SleepFactorRating.onTrack
                        ? PillTone.well
                        : PillTone.accent,
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 17,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    SleepScoreCopy.factorValue(factor),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: scoreSans(
                      size: TdSize.fsLabel,
                      color: td.mut,
                      height: 17 / TdSize.fsLabel,
                    ),
                  ),
                ),
                const SizedBox(width: TdSize.sp10),
                ScoreRatingDots(filled: SleepScoreCopy.ratingDots(rating)),
              ],
            ),
          ),
          if (meter != null) ...[
            _Meter(spec: meter, value: factor.value),
            SizedBox(
              height: 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    meter.start,
                    style: scoreSans(
                      size: TdSize.fsCaption,
                      color: td.mut,
                      height: 14 / TdSize.fsCaption,
                    ),
                  ),
                  Text(
                    meter.end,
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
        ],
      ),
    );
  }
}

/// The factor's scale: OpenPencil's axis extremes and the target marker.
class _MeterSpec {
  const _MeterSpec({
    required this.max,
    required this.marker,
    required this.start,
    required this.end,
  });

  final int max;
  final int? marker;
  final String start;
  final String end;

  static _MeterSpec? of(
    SleepScoreFactor factor,
    SleepScoreAwakeThresholds? t,
  ) => switch (factor.key) {
    SleepScoreCopy.asleepKey => _MeterSpec(
      max: 540,
      marker: factor.need,
      start: SleepScoreCopy.hourAxisStart,
      end: SleepScoreCopy.hourAxisEnd,
    ),
    SleepScoreCopy.awakeKey => _MeterSpec(
      max: 60,
      marker: t?.onTrackMaxMin,
      start: SleepScoreCopy.minuteAxisStart,
      end: SleepScoreCopy.minuteAxisEnd,
    ),
    _ => null,
  };
}

class _Meter extends StatelessWidget {
  const _Meter({required this.spec, required this.value});

  final _MeterSpec spec;
  final int? value;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final valueRatio = value == null
        ? 0.0
        : (value! / spec.max).clamp(0.0, 1.0);
    final marker = spec.marker;
    return SizedBox(
      height: 14,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            top: TdSize.sp2,
            bottom: TdSize.sp2,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: td.well,
                borderRadius: BorderRadius.circular(TdSize.rPill),
              ),
            ),
          ),
          Positioned.fill(
            top: TdSize.sp2,
            bottom: TdSize.sp2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: valueRatio,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: td.ink,
                    borderRadius: BorderRadius.circular(TdSize.rPill),
                  ),
                ),
              ),
            ),
          ),
          if (value != null)
            Align(
              alignment: Alignment(2 * valueRatio - 1, 0),
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: td.ink,
                ),
              ),
            ),
          if (marker != null)
            Align(
              alignment: Alignment(
                2 * (marker / spec.max).clamp(0.0, 1.0) - 1,
                0,
              ),
              child: Container(
                width: 3,
                height: 14,
                decoration: BoxDecoration(
                  color: valueRatio >= marker / spec.max ? td.well : td.ink,
                  borderRadius: BorderRadius.circular(TdSize.rHair),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.controller});

  final SleepScoreController controller;

  @override
  Widget build(BuildContext context) {
    final id = controller.sessionId;
    return Row(
      spacing: TdSize.sp8,
      children: [
        Expanded(
          child: TdButton(
            label: SleepScoreCopy.adjustTimes,
            icon: TdIcons.pencil,
            kind: ButtonKind.secondary,
            onPressed: id == null
                ? null
                : () => Get.toNamed<void>(
                    Routes.adjustSleep(id, controller.dayKey),
                  ),
          ),
        ),
        Expanded(
          child: TdButton(
            label: SleepScoreCopy.delete,
            icon: TdIcons.trash2,
            kind: ButtonKind.secondary,
            onPressed: id == null
                ? null
                : () => Get.toNamed<void>(
                    Routes.deleteSleep(id, controller.dayKey),
                  ),
          ),
        ),
      ],
    );
  }
}
