// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter/rendering.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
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
        SizedBox(
          height: 27,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 40,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    NightCopy.caption,
                    maxLines: 1,
                    softWrap: false,
                    style: nightCaption(context),
                  ),
                ),
              ),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    pending ? NightCopy.dash : controller.title,
                    maxLines: 1,
                    softWrap: false,
                    style: nightSans(
                      size: TdSize.fsSm,
                      color: colors.mut,
                      height: 15 / TdSize.fsSm,
                    ),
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
            SizedBox(
              height: 30,
              child: Align(
                alignment: Alignment.centerRight,
                child: TdHandNote(note),
              ),
            ),
        ],
      ],
    );
  }
}

class _ValueRow extends StatelessWidget {
  const _ValueRow({required this.controller});

  final NightController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final score = controller.score;
    return SizedBox(
      height: NightHero._valueBoxHeight,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              // OpenPencil centres the font's natural line in the 86 px box;
              // Flutter would scale it, so keep natural metrics.
              child: OverflowBox(
                fit: OverflowBoxFit.deferToChild,
                maxHeight: double.infinity,
                alignment: Alignment.centerLeft,
                child: Text(
                  score?.toString() ?? NightCopy.dash,
                  maxLines: 1,
                  softWrap: false,
                  style: nightSans(
                    size: TdSize.fsHero,
                    weight: TdWeight.fwBold,
                    color: colors.ink,
                    letterSpacing: -5,
                  ),
                ),
              ),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp3,
            children: [
              Text(
                NightCopy.slept,
                maxLines: 1,
                softWrap: false,
                style: nightCaption(context),
              ),
              Text(
                NightCopy.duration(controller.sleptMins),
                maxLines: 1,
                softWrap: false,
                style: nightSans(
                  size: TdSize.fsNum30,
                  weight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 38 / TdSize.fsNum30,
                ),
              ),
              Text(
                NightCopy.efficiency(controller.efficiencyPct),
                maxLines: 1,
                softWrap: false,
                style: nightSans(
                  size: TdSize.fsSm,
                  color: colors.mut,
                  height: 15 / TdSize.fsSm,
                ),
              ),
            ],
          ),
        ],
      ),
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
    return SizedBox(
      height: 15,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            NightCopy.vsPrior,
            style: nightSans(
              size: TdSize.fsCaption,
              color: colors.mut,
              height: 14 / TdSize.fsCaption,
            ),
          ),
          Text(
            delta == null ? NightCopy.dash : NightCopy.delta(delta),
            style: nightSans(
              size: TdSize.fsSm,
              weight: TdWeight.fwBold,
              color: colors.acx,
              height: 15 / TdSize.fsSm,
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
