// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_copy.dart';
import 'package:heliolytics/app/modules/today/views/today_parts.dart';

/// The stress strip: the day's word and average over its 14 hourly bars.
class TodayStressCard extends StatelessWidget {
  const TodayStressCard({super.key, required this.controller});

  final TodayController controller;

  /// The strip is a sparkline of the day's hours: its tallest bar fills 18
  /// of the 22 px slot and the other bars keep their share of that peak. The
  /// head carries the day's absolute average.
  static const double _barMax = TdSize.sp18;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final average = controller.stressAvg;
    final bars = controller.stressBars;
    var peak = 0.0;
    for (final bar in bars) {
      final value = bar.value;
      if (value != null && value > peak) peak = value;
    }
    return TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp9,
        horizontal: TdSize.sp14,
      ),
      children: [
        SizedBox(
          height: TdSize.sp15,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Row(
                spacing: TdSize.sp6,
                children: [
                  Icon(TdIcons.activity, size: TdSize.sp14, color: td.acx),
                  const TodayCaption(TodayCopy.stress),
                ],
              ),
              Text(
                TodayCopy.zoneReading(controller.stressZone, average),
                style: todaySans(
                  size: TdSize.fsSm,
                  weight: TdWeight.fwBold,
                  color: td.ink,
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: TdSize.sp22,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp3,
            children: [
              for (final bar in bars)
                Expanded(
                  child: bar.isEmpty
                      ? const SizedBox.shrink()
                      : Container(
                          height: peak <= 0
                              ? 0
                              : bar.value! / peak * _barMax,
                          decoration: BoxDecoration(
                            color: _barColor(td, bar.zone),
                            borderRadius: BorderRadius.circular(TdSize.rHair),
                          ),
                        ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  static Color _barColor(TdColors td, StressZone? zone) => switch (zone) {
    StressZone.high => td.ac,
    StressZone.medium => td.df,
    StressZone.low => td.dl,
    null => td.dl,
  };
}
