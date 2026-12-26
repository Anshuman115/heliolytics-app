// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/stress_zones.dart';
import 'package:heliolytics/core/widgets/stress_zone_parts.dart';
import 'package:heliolytics/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/modules/night/views/night_copy.dart';
import 'package:heliolytics/modules/night/views/night_style.dart';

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
      (NightCopy.low, StressZone.low),
      (NightCopy.medium, StressZone.medium),
      (NightCopy.high, StressZone.high),
    ];
    final splits = [
      for (final (label, zone) in zones)
        _ZoneSplit(
          label: label,
          zone: zone,
          minutes: total == 0 ? null : stress.minutesIn(zone),
          pending: controller.detailsPending.value,
        ),
    ];
    // Three columns no longer hold `6h 40m` once the text is large.
    final narrow =
        (nightCardWidth(context) - TdSize.sp12 * 2) / 3 <
        60 * nightTextScale(context);
    return NightCard(
      gap: TdSize.sp12,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: TdSize.sp8,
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
        StressZoneBar(
          height: _bandHeight,
          weights: [
            for (final zone in StressZone.values) stress.minutesIn(zone),
          ],
        ),
        if (narrow)
          ...splits
        else
          Row(
            spacing: TdSize.sp12,
            children: [for (final split in splits) Expanded(child: split)],
          ),
      ],
    );
  }
}

class _ZoneSplit extends StatelessWidget {
  const _ZoneSplit({
    required this.label,
    required this.zone,
    required this.minutes,
    required this.pending,
  });

  final String label;
  final StressZone zone;
  final int? minutes;

  /// Draws a still bar in the minutes' place while their read is out.
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp3,
        children: [
          Row(
            spacing: TdSize.sp6,
            children: [
              StressZoneDot(zone: zone, size: NightStress._keySize),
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
          NightPending(
            pending: pending,
            width: 48,
            height: 18,
            child: Text(
              NightCopy.duration(minutes),
              semanticsLabel: minutes == null ? NightCopy.notRecorded : null,
              maxLines: 1,
              softWrap: false,
              style: nightSans(
                size: TdSize.fsBody,
                weight: TdWeight.fwBold,
                color: colors.ink,
                height: 18 / TdSize.fsBody,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
