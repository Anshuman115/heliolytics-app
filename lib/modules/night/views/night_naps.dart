// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/modules/night/views/night_copy.dart';
import 'package:heliolytics/modules/night/views/night_style.dart';

/// The naps the night holds, each with its start and end, its length, a four
/// part strip of its stages and their minutes.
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
        Row(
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
        for (final nap in naps)
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp6,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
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
              if (NightCopy.napStages(
                    light: nap.lightMins,
                    deep: nap.deepMins,
                    rem: nap.remMins,
                    awake: nap.wakeMins,
                  )
                  case final stages?) ...[
                _NapStrip(nap: nap),
                Text(
                  stages,
                  style: nightSans(
                    size: TdSize.fsSm,
                    color: colors.mut,
                    height: 15 / TdSize.fsSm,
                  ),
                ),
              ],
            ],
          ),
      ],
    );
  }
}

/// The nap's stages as light, deep, rem and awake blocks, bottom aligned in
/// an 18 px strip.
class _NapStrip extends StatelessWidget {
  const _NapStrip({required this.nap});

  final SleepSession nap;

  static const double _height = 18;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final parts = [
      (nap.lightMins, colors.dl, 6.0),
      (nap.deepMins, colors.dg, _height),
      (nap.remMins, colors.df, 11.0),
      (nap.wakeMins, colors.ac, _height),
    ];
    return SizedBox(
      height: _height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: TdSize.sp2,
        children: [
          for (final (mins, color, height) in parts)
            Expanded(
              flex: mins <= 0 ? 1 : mins,
              child: Container(
                height: height,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(TdSize.rHair),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
