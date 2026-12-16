// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/app/modules/night/views/night_copy.dart';
import 'package:heliolytics/app/modules/night/views/night_style.dart';

/// The minutes spent in each stage, as a label, a share of the longest stage
/// and the duration.
class NightStages extends StatelessWidget {
  const NightStages({super.key, required this.controller});

  final NightController controller;

  static const double _trackWidth = 158;

  /// OpenPencil leaves four pixels of track either side of the fill.
  static const double _fillWidth = 150;
  static const double _trackHeight = 10;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final rows = [
      (NightCopy.deep, controller.deepMins, colors.dg),
      (NightCopy.rem, controller.remMins, colors.df),
      (NightCopy.light, controller.lightMins, colors.dl),
      (NightCopy.awake, controller.awakeMins, colors.ac),
    ];
    final longest = controller.maxStageMins;
    return NightCard(
      gap: TdSize.sp4,
      children: [
        Text(NightCopy.stages, style: nightCaption(context)),
        for (final (label, mins, color) in rows)
          _Row(
            label: label,
            mins: mins,
            color: color,
            share: (longest == null || longest <= 0 || mins == null)
                ? null
                : mins / longest,
          ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.mins,
    required this.color,
    required this.share,
  });

  final String label;
  final int? mins;
  final Color color;
  final double? share;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final fill = share;
    return SizedBox(
      height: 17,
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: nightSans(
                size: TdSize.fsLabel,
                color: colors.mut,
                height: 17 / TdSize.fsLabel,
              ),
            ),
          ),
          const SizedBox(width: TdSize.sp10),
          SizedBox(
            width: NightStages._trackWidth,
            child: Center(
              child: SizedBox(
                height: NightStages._trackHeight,
                child: fill == null
                    ? null
                    : Align(
                        alignment: Alignment.centerLeft,
                        child: SizedBox(
                          width: (NightStages._fillWidth * fill).clamp(
                            0.0,
                            NightStages._fillWidth,
                          ),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(TdSize.rPill),
                            ),
                          ),
                        ),
                      ),
              ),
            ),
          ),
          const Spacer(),
          SizedBox(
            width: 58,
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(
                NightCopy.duration(mins),
                maxLines: 1,
                softWrap: false,
                style: nightSans(
                  size: TdSize.fsLabel,
                  weight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 17 / TdSize.fsLabel,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
