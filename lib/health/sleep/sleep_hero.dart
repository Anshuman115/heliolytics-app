import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_score_ring.dart';
import 'package:heliolytics/ui/components/helio_notched_card.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/health/data/health_sample.dart';
import 'package:heliolytics/health/sleep/sleep_stage.dart';
import 'package:heliolytics/health/sleep/sleep_performance_bars.dart';
import 'package:heliolytics/health/data/day_bundle.dart';
import 'package:heliolytics/ui/sample_window.dart';
import 'package:heliolytics/health/stress/stress_zones.dart';
import 'package:heliolytics/health/sleep/sleep_colors.dart';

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
    final day = bundle.day;
    final sleep = bundle.mainSleep;
    final score = day?.sleepScore ?? sleep?.score;
    final mins = day?.sleepMins ?? sleep?.totalMins;
    final progress = score != null ? score / 100.0 : null;
    final highSleepStress = _highSleepStress(sleep);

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
                sleepEfficiency: day?.sleepEfficiencyPct,
                highSleepStress: highSleepStress,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Share of overnight stress samples at or above 80, from real 0x13 points.
  int? _highSleepStress(SleepSession? sleep) {
    if (sleep == null || stressSamples.isEmpty) return null;
    final overnight = stressSamples
        .where(
          (sample) => inSampleWindow(sample.sampledAt, sleep.startedAt, sleep.endedAt),
        )
        .toList();
    if (overnight.isEmpty) return null;
    final high = overnight.where((sample) => stressZoneOf(sample.value) == StressZone.high).length;
    return (high * 100 / overnight.length).round();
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
