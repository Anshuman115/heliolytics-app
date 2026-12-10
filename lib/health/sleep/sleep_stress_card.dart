import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/data/models/health_sample.dart';
import 'package:heliolytics/health/stress/stress_day_chart.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';

class SleepStressCard extends StatelessWidget {
  const SleepStressCard({super.key, required this.samples});

  final List<HealthSample> samples;

  @override
  Widget build(BuildContext context) {
    final percentage = highStressShare(samples) ?? 0;
    return HelioSurfaceCard(
      padding: const EdgeInsets.all(HelioSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('SLEEP STRESS', style: HelioTypography.sectionTitle),
              const Spacer(),
              const Icon(
                Icons.info_outline,
                size: 22,
                color: HelioColors.textSecondary,
              ),
            ],
          ),
          const SizedBox(height: HelioSpacing.md),
          Text(
            '$percentage%',
            style: HelioTypography.scoreLarge.copyWith(fontSize: 40),
          ),
          const SizedBox(height: HelioSpacing.md),
          StressDayChart(samples: samples),
        ],
      ),
    );
  }
}
