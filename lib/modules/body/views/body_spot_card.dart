// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_large_text.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/hr_detail.dart';
import 'package:heliolytics/modules/body/views/body_copy.dart';

/// The manual spot readings: one row per reading, or the empty summary row.
class BodySpotCard extends StatelessWidget {
  const BodySpotCard({super.key, required this.readings});

  final List<SpotReading> readings;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    if (readings.isEmpty) {
      return const TdCard(
        padding: EdgeInsets.symmetric(
          horizontal: TdSize.sp20,
          vertical: TdSize.sp6,
        ),
        child: _Row(
          icon: TdIcons.heart,
          title: BodyCopy.spotReadingsShort,
          value: BodyCopy.noSpotReadings,
        ),
      );
    }
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp18,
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
    final titleText = Text(
      title,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsBody,
        fontWeight: TdWeight.fwMedium,
        color: colors.ink,
        height: 18 / TdSize.fsBody,
      ),
    );
    final valueText = Text(
      value,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsCaption,
        fontWeight: TdWeight.fwRegular,
        color: colors.mut,
        height: 14 / TdSize.fsCaption,
      ),
    );
    final stacked = tdStackedText(context);
    return MergeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 33),
        child: Row(
          spacing: TdSize.sp10,
          children: [
            Icon(icon, size: 17, color: colors.acx),
            Expanded(
              child: stacked
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: TdSize.sp2,
                      children: [titleText, valueText],
                    )
                  : titleText,
            ),
            if (!stacked) valueText,
          ],
        ),
      ),
    );
  }
}
