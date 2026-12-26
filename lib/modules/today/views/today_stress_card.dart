// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/value_fade.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/modules/today/views/today_copy.dart';
import 'package:heliolytics/modules/today/views/today_parts.dart';

/// The stress strip: the day's word and average over its 14 hourly bars.
class TodayStressCard extends StatelessWidget {
  const TodayStressCard({super.key, required this.controller});

  final TodayController controller;

  /// The strip is a sparkline of the day's hours: its tallest bar fills the
  /// slot under the latest dot and the other bars keep their share of that
  /// peak. The head carries the day's absolute average.
  static const double _slot = TdSize.sp22;
  static const double _barMax = _slot - TodayStressBarMark.dotRoom;

  @override
  Widget build(BuildContext context) =>
      TodayObx(controller: controller, builder: _build);

  Widget _build(BuildContext context) {
    final td = context.td;
    final reading = TodayCopy.zoneReading(
      controller.stressZone,
      controller.stressAvg,
    );
    final bars = controller.stressBars;
    var peak = 0.0;
    for (final bar in bars) {
      final value = bar.value;
      if (value != null && value > peak) peak = value;
    }
    return TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp13,
        horizontal: TdSize.sp14,
      ),
      gap: TodayCard.supportingGap,
      children: [
        TodayHead(
          minHeight: TdSize.sp15,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: TdSize.sp6,
              children: [
                Icon(TdIcons.activity, size: TdSize.sp14, color: td.acx),
                const TodayCaption(TodayCopy.stress),
              ],
            ),
            ValueFade(
              entity: controller.displayedDayKey,
              value: reading,
              child: Text(
                reading,
                style: todaySans(
                  size: TdSize.fsSm,
                  weight: TdWeight.fwBold,
                  color: td.ink,
                ),
              ),
            ),
          ],
        ),
        SizedBox(
          height: _slot,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp3,
            children: [
              // The strip ends at the latest reading's hour.
              for (final (index, bar) in bars.indexed)
                Expanded(
                  child: bar.isEmpty
                      ? const SizedBox.shrink()
                      : TodayStressBarMark(
                          height: peak <= 0
                              ? 0
                              : bar.value! / peak * _barMax,
                          zone: bar.zone,
                          latest: index == bars.length - 1,
                        ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
