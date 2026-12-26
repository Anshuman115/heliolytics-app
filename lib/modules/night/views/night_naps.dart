// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/modules/night/views/night_copy.dart';
import 'package:heliolytics/modules/night/views/night_style.dart';

/// The naps the night holds, each with its start and end, its length, a strip
/// of the stages it has and their minutes.
class NightNaps extends StatelessWidget {
  const NightNaps({super.key, required this.controller});

  final NightController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final naps = controller.napSessions;
    return NightCard(
      gap: TdSize.sp12,
      children: [
        MergeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(NightCopy.napHead, style: nightCaption(context)),
              Text(
                NightCopy.count(naps.length),
                style: nightSans(
                  size: TdSize.fsLabel,
                  weight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 17 / TdSize.fsLabel,
                ),
              ),
            ],
          ),
        ),
        for (final nap in naps) _Nap(nap: nap),
      ],
    );
  }
}

class _Nap extends StatelessWidget {
  const _Nap({required this.nap});

  final SleepSession nap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    // A cut stage list leaves the awake total unknown, as on the night.
    final awake = nap.stagesTruncated ? 0 : nap.wakeMins;
    final parts = [
      (SleepStageKind.light, nap.lightMins, 6.0),
      (SleepStageKind.deep, nap.deepMins, _stripHeight),
      (SleepStageKind.rem, nap.remMins, 11.0),
      (SleepStageKind.awake, awake, _stripHeight),
    ].where((part) => part.$2 > 0);
    return MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          Row(
            spacing: TdSize.sp8,
            children: [
              Expanded(
                child: Text(
                  NightCopy.napTimes(
                    formatChartTime(nap.startedAt),
                    formatChartTime(nap.endedAt),
                  ),
                  style: nightSans(
                    size: TdSize.fsBody,
                    weight: TdWeight.fwBold,
                    color: colors.ink,
                    height: 18 / TdSize.fsBody,
                  ),
                ),
              ),
              Text(
                NightCopy.duration(nap.totalMins),
                style: nightSans(
                  size: TdSize.fsLabel,
                  color: colors.mut,
                  height: 17 / TdSize.fsLabel,
                ),
              ),
            ],
          ),
          if (parts.isNotEmpty)
            SizedBox(
              height: _stripHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: TdSize.sp2,
                children: [
                  for (final (kind, mins, height) in parts)
                    Expanded(
                      flex: mins,
                      child: Container(
                        height: height,
                        decoration: nightStageFill(
                          colors,
                          kind,
                          radius: TdSize.rHair,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          Text(
            NightCopy.napStages(
              light: nap.lightMins,
              deep: nap.deepMins,
              rem: nap.remMins,
              awake: awake,
              cut: nap.stagesTruncated,
            ),
            style: nightSans(
              size: TdSize.fsSm,
              color: colors.mut,
              height: 15 / TdSize.fsSm,
            ),
          ),
        ],
      ),
    );
  }

  static const double _stripHeight = 18;
}
