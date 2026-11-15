import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/health/data/day_bundle.dart';
import 'package:heliolytics/health/data/health_sample.dart';
import 'package:heliolytics/health/sleep/sleep_stage.dart';
import 'package:heliolytics/health/sleep/sleep_hypnogram_chart.dart';
import 'package:heliolytics/health/sleep/sleep_efficiency_panel.dart';
import 'package:heliolytics/health/sleep/sleep_stress_card.dart';
import 'package:heliolytics/ui/sample_window.dart';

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
    final day = bundle.day;
    final sleep = bundle.mainSleep;
    final deep = day?.sleepDeepMins ?? sleep?.deepMins ?? 0;
    final rem = day?.sleepRemMins ?? sleep?.remMins ?? 0;
    final light = day?.sleepLightMins ?? sleep?.lightMins ?? 0;
    final wake = sleep?.wakeMins ?? day?.sleepWakeMins ?? 0;
    final total = day?.sleepMins ?? sleep?.totalMins ?? deep + rem + light;
    final overnightStress = _overnightStress(sleep, stressSamples);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HelioSurfaceCard(
          padding: const EdgeInsets.all(HelioSpacing.lg),
          child: SleepEfficiencyPanel(
            totalMinutes: total,
            awakeMinutes: wake,
            deepMinutes: deep,
            remMinutes: rem,
            lightMinutes: light,
            efficiencyPct: day?.sleepEfficiencyPct,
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

  /// Keeps only real stress samples inside the main sleep interval.
  List<HealthSample> _overnightStress(
    SleepSession? sleep,
    List<HealthSample> samples,
  ) {
    if (sleep == null) return samples;
    return samples
        .where(
          (sample) => inSampleWindow(sample.sampledAt, sleep.startedAt, sleep.endedAt),
        )
        .toList();
  }
}
