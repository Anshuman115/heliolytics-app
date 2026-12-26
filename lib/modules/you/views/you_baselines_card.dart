// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/modules/you/controllers/you_controller.dart';
import 'package:heliolytics/modules/you/views/you_compact.dart';
import 'package:heliolytics/modules/you/views/you_copy.dart';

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
    final columns = youCompact(context) ? 2 : rows.length;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp16,
        vertical: TdSize.sp15,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp11,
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
                controller.normalFailed.value
                    ? YouCopy.notLoaded
                    : YouCopy.baselineWindow,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsXs,
                  height: TdSize.sp13 / TdSize.fsXs,
                  color: colors.mut,
                ),
              ),
            ],
          ),
          for (var from = 0; from < rows.length; from += columns)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp8,
              children: [
                for (final (label, value) in rows.skip(from).take(columns))
                  Expanded(
                    child: MergeSemantics(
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
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
