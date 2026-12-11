// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_copy.dart';
import 'package:heliolytics/app/modules/today/views/today_parts.dart';

/// The overnight vitals card: the five readings against the user's own usual
/// band, plus the caption that counts the ones off or missing.
class TodayBodyCard extends StatelessWidget {
  const TodayBodyCard({super.key, required this.controller});

  final TodayController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TodayCard(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const TodayCaption(TodayCopy.body),
            Text(
              _summary(),
              style: todaySans(
                size: TdSize.fsXs,
                weight: TdWeight.fwBold,
                color: td.acx,
              ),
            ),
          ],
        ),
        Row(
          spacing: TdSize.sp6,
          children: [
            for (final vital in controller.vitals)
              Expanded(
                child: TdSignal(
                  size: SignalSize.compact,
                  label: TodayCopy.vitalLabel(vital.vital.name),
                  value: _value(vital),
                  tone: switch (vital.status) {
                    TodayVitalStatus.missing => SignalTone.missing,
                    TodayVitalStatus.low ||
                    TodayVitalStatus.high => SignalTone.accent,
                    TodayVitalStatus.within => SignalTone.normal,
                  },
                ),
              ),
          ],
        ),
      ],
    );
  }

  String _summary() => switch (controller.bodySummary) {
    TodayBodySummary.allNormal => TodayCopy.allNormal,
    TodayBodySummary.off => TodayCopy.off(controller.offVitalCount),
    TodayBodySummary.missing => TodayCopy.missing(controller.missingVitalCount),
  };

  /// The value as Pen writes it: the unit for SpO2 and an arrow for a reading
  /// outside its band.
  static String? _value(TodayVitalRead vital) {
    final value = vital.value;
    if (value == null) return null;
    final unit = vital.vital == TodayVital.spo2 ? TodayCopy.percentSuffix : '';
    final arrow = switch (vital.status) {
      TodayVitalStatus.low => '\u2193',
      TodayVitalStatus.high => '\u2191',
      TodayVitalStatus.within || TodayVitalStatus.missing => '',
    };
    return '$value$unit$arrow';
  }
}
