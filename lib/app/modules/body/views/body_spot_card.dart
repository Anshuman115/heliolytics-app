// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/hr_detail.dart';
import 'package:heliolytics/app/modules/body/controllers/body_controller.dart';
import 'package:heliolytics/app/modules/body/views/body_copy.dart';

/// The manual spot readings: one row per reading, or the empty summary row.
class BodySpotCard extends StatelessWidget {
  const BodySpotCard({super.key, required this.controller, required this.readings});

  final BodyController controller;
  final List<SpotReading> readings;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    if (readings.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(
          horizontal: TdSize.sp20,
          vertical: TdSize.sp6,
        ),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(TdSize.rCard),
        ),
        child: const _Row(
          icon: TdIcons.heart,
          title: BodyCopy.spotReadingsShort,
          value: BodyCopy.noneToday,
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp18,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          Text(
            BodyCopy.spotReadings,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              color: colors.mut,
              height: 14 / TdSize.fsCaption,
            ),
          ),
          for (final reading in readings)
            _Row(
              icon: reading.kind == SpotReadingKind.stress
                  ? TdIcons.activity
                  : TdIcons.heart,
              title: formatChartTime(reading.sampledAt),
              value: _value(reading),
            ),
        ],
      ),
    );
  }

  static String _value(SpotReading reading) => switch (reading.kind) {
    SpotReadingKind.stress =>
      '${BodyCopy.stressPrefix}${reading.value.round()}',
    SpotReadingKind.heartRate => '${reading.value.round()} ${BodyCopy.bpm}',
    null => '${reading.value.round()}',
  };
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, required this.value});

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      height: 33,
      child: Row(
        spacing: TdSize.sp10,
        children: [
          Icon(icon, size: 17, color: colors.acx),
          Text(
            title,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBody,
              fontWeight: TdWeight.fwMedium,
              color: colors.ink,
              height: 18 / TdSize.fsBody,
            ),
          ),
          const Spacer(),
          Text(
            value,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 14 / TdSize.fsCaption,
            ),
          ),
          Icon(TdIcons.chevronRight, size: 14, color: colors.dim),
        ],
      ),
    );
  }
}
