import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/health_sample.dart';
import 'package:heliolytics/health/sleep/sleep_hypnogram_chart.dart';
import 'package:heliolytics/health/sleep/sleep_efficiency_panel.dart';
import 'package:heliolytics/health/sleep/sleep_stress_card.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/health/sleep/sleep_summary.dart';

class SleepNightDetailCard extends StatelessWidget {
  const SleepNightDetailCard({
    super.key,
    required this.bundle,
    this.stressSamples = const [],
  });

  final DayBundle bundle;
  final List<HealthSample> stressSamples;

  @override
  Widget build(BuildContext context) {
    final summary = resolveSleep(bundle);
    final sleep = bundle.mainSleep;
    final overnightStress = sleep == null
        ? stressSamples
        : stressSamplesInSleep(stressSamples, [sleep]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HelioSurfaceCard(
          padding: const EdgeInsets.all(HelioSpacing.lg),
          child: SleepEfficiencyPanel(
            totalMinutes: summary.totalMins ?? 0,
            awakeMinutes: summary.wakeMins,
            deepMinutes: summary.deepMins,
            remMinutes: summary.remMins,
            lightMinutes: summary.lightMins,
            efficiencyPct: summary.efficiencyPct,
            stages: sleep?.stages ?? const [],
          ),
        ),
        if (sleep != null && sleep.stagesTruncated) ...[
          const SizedBox(height: HelioSpacing.sm),
          Text(
            'The strap returned only part of the stage timeline for this night.',
            style: HelioTypography.bodyMuted,
          ),
        ],
        if (overnightStress.length > 1) ...[
          const SizedBox(height: HelioSpacing.lg),
          SleepStressCard(samples: overnightStress),
        ],
        if (sleep != null && sleep.stages.isNotEmpty) ...[
          const SizedBox(height: HelioSpacing.lg),
          HelioSurfaceCard(
            padding: const EdgeInsets.all(HelioSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('SLEEP CYCLE', style: HelioTypography.sectionTitle),
                const SizedBox(height: HelioSpacing.sm),
                SleepHypnogramChart(stages: sleep.stages),
              ],
            ),
          ),
        ],
      ],
    );
  }

}
