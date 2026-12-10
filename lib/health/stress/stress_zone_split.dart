import 'package:flutter/material.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/health/stress/stress_zone_color.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';

class StressZoneSplit extends StatelessWidget {
  final StressSplit split;

  const StressZoneSplit({super.key, required this.split});

  @override
  Widget build(BuildContext context) {
    if (!split.hasData) {
      return Text(
        'No stress readings for this period.',
        style: HelioTypography.bodyMuted,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _bar(),
        const SizedBox(height: HelioSpacing.md),
        Row(
          children: [
            for (final z in StressZone.values)
              Expanded(child: _legend(z)),
          ],
        ),
      ],
    );
  }

  Widget _bar() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        height: 10,
        child: Row(
          children: [
            for (final z in StressZone.values)
              if (split.minutesIn(z) > 0)
                Expanded(
                  flex: split.minutesIn(z),
                  child: ColoredBox(color: stressZoneColor(z)),
                ),
          ],
        ),
      ),
    );
  }

  Widget _legend(StressZone z) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          formatSleepDurationShort(split.minutesIn(z)),
          style: HelioTypography.scoreMedium.copyWith(fontSize: 20),
        ),
        const SizedBox(height: HelioSpacing.xs),
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: stressZoneColor(z),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 5),
            Text(
              stressZoneLabel(z),
              style: HelioTypography.capsLabel.copyWith(fontSize: 10),
            ),
          ],
        ),
      ],
    );
  }
}
