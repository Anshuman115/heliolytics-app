// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/text_width.dart';
import 'package:heliolytics/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/modules/night/views/night_copy.dart';
import 'package:heliolytics/modules/night/views/night_style.dart';

/// The Night hero: the score, the time slept and the efficiency, the move
/// against the prior 30 days, and the broken night note.
class NightHero extends StatelessWidget {
  const NightHero({super.key, required this.controller, this.pending = false});

  final NightController controller;

  /// Draws the failed frame's dash pair in place of the numbers.
  final bool pending;

  static const double _valueBoxHeight = 86;

  @override
  Widget build(BuildContext context) => Obx(() => _card(context));

  /// The Rx reads sit inside this Obx, so a late reply redraws the card.
  Widget _card(BuildContext context) {
    final colors = context.td;
    final note = controller.note;
    return NightCard(
      gap: TdSize.sp10,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 27),
          child: Row(
            spacing: TdSize.sp8,
            children: [
              Text(
                NightCopy.caption,
                maxLines: 1,
                softWrap: false,
                style: nightCaption(context),
              ),
              Expanded(
                child: Text(
                  pending ? NightCopy.dash : controller.title,
                  textAlign: TextAlign.end,
                  style: nightSans(
                    size: TdSize.fsSm,
                    color: colors.mut,
                    height: 15 / TdSize.fsSm,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (pending)
          const SizedBox(
            height: 88,
            child: Align(
              alignment: Alignment.centerLeft,
              child: _PendingDashes(),
            ),
          )
        else ...[
          _ValueRow(controller: controller),
          _VsRow(controller: controller),
          if (note != null)
            Align(alignment: Alignment.centerRight, child: TdHandNote(note)),
        ],
      ],
    );
  }
}

/// The score beside the time slept, or above it when the two do not fit.
class _ValueRow extends StatelessWidget {
  const _ValueRow({required this.controller});

  final NightController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final word = controller.score?.toString() ?? NightCopy.dash;
    final slept = NightCopy.duration(controller.sleptMins);
    final scoreStyle = nightSans(
      size: TdSize.fsHero,
      weight: TdWeight.fwBold,
      color: colors.ink,
      letterSpacing: -5,
    );
    final sleptStyle = nightSans(
      size: TdSize.fsNum30,
      weight: TdWeight.fwBold,
      color: colors.ink,
      height: 38 / TdSize.fsNum30,
    );
    final stacked =
        textWidth(context, word, scoreStyle) +
            TdSize.sp12 +
            textWidth(context, slept, sleptStyle) >
        nightCardWidth(context);
    final score = Semantics(
      label: NightCopy.scoreSpoken(controller.score),
      excludeSemantics: true,
      child: SizedBox(
        height:
            MediaQuery.textScalerOf(context).scale(TdSize.fsHero) *
            NightHero._valueBoxHeight /
            TdSize.fsHero,
        child: Align(
          alignment: Alignment.centerLeft,
          // OpenPencil centres the font's natural line in the 86 px box;
          // Flutter would scale it, so keep natural metrics.
          child: OverflowBox(
            fit: OverflowBoxFit.deferToChild,
            maxHeight: double.infinity,
            alignment: Alignment.centerLeft,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                word,
                maxLines: 1,
                softWrap: false,
                style: scoreStyle,
              ),
            ),
          ),
        ),
      ),
    );
    final time = MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: stacked
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.end,
        spacing: TdSize.sp3,
        children: [
          Text(
            NightCopy.slept,
            maxLines: 1,
            softWrap: false,
            style: nightCaption(context),
          ),
          Text(
            slept,
            semanticsLabel: controller.sleptMins == null
                ? NightCopy.notRecorded
                : null,
            maxLines: 1,
            softWrap: false,
            style: sleptStyle,
          ),
          NightPending(
            pending: controller.detailsPending.value,
            alignment: stacked ? Alignment.centerLeft : Alignment.centerRight,
            width: 84,
            height: 15,
            child: Text(
              NightCopy.efficiency(controller.efficiencyPct),
              style: nightSans(
                size: TdSize.fsSm,
                color: colors.mut,
                height: 15 / TdSize.fsSm,
              ),
            ),
          ),
        ],
      ),
    );
    return stacked
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp8,
            children: [score, time],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: score),
              time,
            ],
          );
  }
}

class _VsRow extends StatelessWidget {
  const _VsRow({required this.controller});

  final NightController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final delta = controller.scoreDelta;
    return MergeSemantics(
      child: Row(
        spacing: TdSize.sp8,
        children: [
          Expanded(
            child: Text(
              NightCopy.vsPrior,
              style: nightSans(
                size: TdSize.fsCaption,
                color: colors.mut,
                height: 14 / TdSize.fsCaption,
              ),
            ),
          ),
          NightPending(
            pending: controller.detailsPending.value,
            alignment: Alignment.centerRight,
            width: 24,
            height: 15,
            child: Text(
              delta == null ? NightCopy.dash : NightCopy.delta(delta),
              semanticsLabel: delta == null ? NightCopy.notRecorded : null,
              style: nightSans(
                size: TdSize.fsSm,
                weight: TdWeight.fwBold,
                color: colors.acx,
                height: 15 / TdSize.fsSm,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingDashes extends StatelessWidget {
  const _PendingDashes();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    Widget dash() => Container(
      width: 60,
      height: 16,
      decoration: BoxDecoration(
        color: colors.dl,
        borderRadius: BorderRadius.circular(TdSize.rPill),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: TdSize.sp8,
      children: [dash(), dash()],
    );
  }
}
