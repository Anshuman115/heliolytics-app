// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/you/controllers/you_controller.dart';
import 'package:heliolytics/app/modules/you/views/you_copy.dart';

/// The last 30 nights' usual band for each sleep signal.
class YouBaselinesCard extends StatelessWidget {
  const YouBaselinesCard({super.key, required this.controller});

  final YouController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final rows = [
      (
        YouCopy.hrv,
        YouCopy.band(controller.hrvBaseline?.low, controller.hrvBaseline?.high),
      ),
      (
        YouCopy.rhr,
        YouCopy.band(controller.rhrBaseline?.low, controller.rhrBaseline?.high),
      ),
      (
        YouCopy.breath,
        YouCopy.band(
          controller.breathBaseline?.low,
          controller.breathBaseline?.high,
        ),
      ),
      (
        YouCopy.temp,
        YouCopy.symmetricBand(
          controller.tempBaseline?.low,
          controller.tempBaseline?.high,
        ),
      ),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp16,
        vertical: TdSize.sp11,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp7,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  YouCopy.baselines,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwMedium,
                    height: TdSize.sp14 / TdSize.fsCaption,
                    letterSpacing: TdSize.lsCaps,
                    color: colors.mut,
                  ),
                ),
              ),
              Text(
                YouCopy.baselineWindow,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsXs,
                  height: TdSize.sp13 / TdSize.fsXs,
                  color: colors.mut,
                ),
              ),
            ],
          ),
          Row(
            spacing: TdSize.sp8,
            children: [
              for (final (label, value) in rows)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsXs,
                          height: TdSize.sp13 / TdSize.fsXs,
                          color: colors.mut,
                        ),
                      ),
                      Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.clip,
                        softWrap: false,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsLabel,
                          fontWeight: TdWeight.fwBold,
                          height: 17 / TdSize.fsLabel,
                          color: colors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
