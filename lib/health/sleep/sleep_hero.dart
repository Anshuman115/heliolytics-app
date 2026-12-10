import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_score_ring.dart';
import 'package:heliolytics/ui/components/helio_notched_card.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/app/data/models/health_sample.dart';
import 'package:heliolytics/health/sleep/sleep_performance_bars.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/health/sleep/sleep_colors.dart';
import 'package:heliolytics/health/sleep/sleep_summary.dart';

class SleepHero extends StatelessWidget {
  final DayBundle bundle;
  final List<HealthSample> stressSamples;

  const SleepHero({
    super.key,
    required this.bundle,
    this.stressSamples = const [],
  });

  @override
  Widget build(BuildContext context) {
    final summary = resolveSleep(bundle);
    final sleep = bundle.mainSleep;
    final score = summary.score;
    final mins = summary.totalMins;
    final progress = score != null ? score / 100.0 : null;
    final highSleepStress = sleep == null
        ? null
        : highStressShare(stressSamplesInSleep(stressSamples, [sleep]));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: HelioScoreRing(
            size: HelioRingSize.heroXl,
            progress: progress,
            label: 'Sleep\nPerformance',
            value: score != null ? '$score%' : '—',
            color: HelioColors.sleepBlue,
            footer: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _scoreBar(HelioColors.ringTrack),
                const SizedBox(width: 5),
                _scoreBar(qualityTierColor(score ?? 0)),
                const SizedBox(width: 5),
                _scoreBar(HelioColors.ringTrack),
              ],
            ),
          ),
        ),
        const SizedBox(height: HelioSpacing.xl),
        HelioNotchedCard(
          padding: const EdgeInsets.all(HelioSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SleepPerformanceBars(
                sleepMins: mins,
                sleepEfficiency: summary.efficiencyPct,
                highSleepStress: highSleepStress,
              ),
            ],
          ),
        ),
      ],
    );
  }


  Widget _scoreBar(Color color) => Container(
    width: 16,
    height: 4,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(2),
    ),
  );
}
