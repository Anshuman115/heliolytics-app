import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_radii.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/health/sleep/sleep_colors.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/health/sleep/sleep_summary.dart';

class HomeSleepSummaryCard extends StatelessWidget {
  const HomeSleepSummaryCard({
    super.key,
    required this.bundle,
    required this.onTap,
  });

  final DayBundle bundle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sleep = resolveSleep(bundle);
    return HelioSurfaceCard(
    onTap: onTap,
    padding: const EdgeInsets.all(HelioSpacing.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text("LAST NIGHT'S SLEEP", style: HelioTypography.sectionTitle),
            const Spacer(),
            const Icon(
              Icons.chevron_right,
              color: HelioColors.textMuted,
              size: 22,
            ),
          ],
        ),
        const SizedBox(height: HelioSpacing.lg),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              sleep.score == null ? '—' : '${sleep.score}%',
              style: HelioTypography.scoreLarge.copyWith(
                color: HelioColors.sleepBlue,
                fontSize: 34,
              ),
            ),
            const SizedBox(width: HelioSpacing.sm),
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Text('performance', style: HelioTypography.bodyMuted),
            ),
            const Spacer(),
            Text(
              sleep.totalMins == null ? '—' : formatSleepDurationShort(sleep.totalMins!),
              style: HelioTypography.scoreMedium.copyWith(fontSize: 28),
            ),
            const SizedBox(width: HelioSpacing.xs),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('asleep', style: HelioTypography.bodyMuted),
            ),
          ],
        ),
        const SizedBox(height: HelioSpacing.md),
        ClipRRect(
          borderRadius: BorderRadius.circular(HelioRadii.sm),
          child: Row(
            children: [
              _stage(sleep.lightMins, SleepStageKind.light.color),
              _stage(sleep.remMins, SleepStageKind.rem.color),
              _stage(sleep.deepMins, SleepStageKind.deep.color),
              _stage(sleep.wakeMins, SleepStageKind.awake.color),
            ],
          ),
        ),
        const SizedBox(height: HelioSpacing.sm),
        Row(
          children: [
            _label(SleepStageKind.light.label.toUpperCase(), sleep.lightMins),
            _label(SleepStageKind.rem.label.toUpperCase(), sleep.remMins),
            _label(SleepStageKind.deep.label.toUpperCase(), sleep.deepMins),
            _label(SleepStageKind.awake.label.toUpperCase(), sleep.wakeMins),
          ],
        ),
      ],
    ),
  );
  }

  Widget _stage(int minutes, Color color) => Expanded(
    flex: minutes.clamp(1, 1440),
    child: Container(height: 8, color: color),
  );

  Widget _label(String label, int minutes) => Expanded(
    child: Text(
      '$label ${minutes}m',
      style: HelioTypography.capsLabel.copyWith(fontSize: 9),
      overflow: TextOverflow.ellipsis,
    ),
  );
}
