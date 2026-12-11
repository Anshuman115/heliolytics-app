// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/app/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/app/modules/night/views/night_copy.dart';
import 'package:heliolytics/app/modules/night/views/night_style.dart';

/// The night's stress split: a band of the three zones and the minutes in
/// each of them.
class NightStress extends StatelessWidget {
  const NightStress({super.key, required this.controller});

  final NightController controller;

  static const double _bandHeight = 10;
  static const double _keySize = 8;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final stress = controller.sleepStress;
    final total = stress.total;
    final zones = [
      (NightCopy.low, StressZone.low, colors.df),
      (NightCopy.med, StressZone.medium, colors.dg),
      (NightCopy.high, StressZone.high, colors.ac),
    ];
    return NightCard(
      gap: TdSize.sp12,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(NightCopy.stress, style: nightCaption(context)),
            Text(
              NightCopy.duringSleep,
              style: nightSans(
                size: TdSize.fsCaption,
                color: colors.mut,
                height: 14 / TdSize.fsCaption,
              ),
            ),
          ],
        ),
        SizedBox(
          height: _bandHeight,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(TdSize.rPill),
            child: ColoredBox(
              color: colors.well,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (_, zone, color) in zones)
                    if (stress.minutesIn(zone) > 0)
                      Expanded(
                        flex: stress.minutesIn(zone),
                        child: ColoredBox(color: color),
                      ),
                ],
              ),
            ),
          ),
        ),
        Row(
          spacing: TdSize.sp12,
          children: [
            for (final (label, zone, color) in zones)
              Expanded(
                child: _ZoneSplit(
                  label: label,
                  color: color,
                  minutes: total == 0 ? null : stress.minutesIn(zone),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _ZoneSplit extends StatelessWidget {
  const _ZoneSplit({
    required this.label,
    required this.color,
    required this.minutes,
  });

  final String label;
  final Color color;
  final int? minutes;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp3,
      children: [
        Row(
          spacing: TdSize.sp6,
          children: [
            SizedBox(
              width: NightStress._keySize,
              height: NightStress._keySize,
              child: DecoratedBox(
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
            ),
            Text(
              label,
              style: nightSans(
                size: TdSize.fsCaption,
                color: colors.mut,
                height: 14 / TdSize.fsCaption,
              ),
            ),
          ],
        ),
        Text(
          NightCopy.duration(minutes),
          maxLines: 1,
          softWrap: false,
          style: nightSans(
            size: TdSize.fsBody,
            weight: TdWeight.fwBold,
            color: colors.ink,
            height: 18 / TdSize.fsBody,
          ),
        ),
      ],
    );
  }
}
