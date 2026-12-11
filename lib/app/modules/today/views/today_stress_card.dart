// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_copy.dart';
import 'package:heliolytics/app/modules/today/views/today_parts.dart';

/// The stress strip: the day's word and average over its 14 half-day bars.
class TodayStressCard extends StatelessWidget {
  const TodayStressCard({super.key, required this.controller});

  final TodayController controller;

  /// The bar heights Pen draws, oldest first. The server serves one average
  /// for the day, not a half-day series, so the motif is fixed.
  static const List<double> _heights = [
    7,
    8,
    6,
    9,
    12,
    15,
    11,
    9,
    13,
    18,
    14,
    10,
    8,
    7,
  ];

  /// A day at or above 35 draws the firmer bars, as Pen draws the 37 and 41
  /// averages; a calmer day draws the pale ones.
  static const double _firmAbove = 35;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final average = controller.stressAvg;
    final firm = average != null && average >= _firmAbove;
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
              for (final height in _heights)
                Expanded(
                  child: Container(
                    height: height,
                    decoration: BoxDecoration(
                      color: firm ? td.df : td.dl,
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
}
