import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/data/models/health_sample.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/health/stress/stress_zone_split.dart';
import 'package:get/get.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

class StressSleepSummaryCard extends StatelessWidget {
  const StressSleepSummaryCard({
    super.key,
    required this.samples,
    required this.dayKey,
  });

  final List<HealthSample> samples;
  final String dayKey;

  @override
  Widget build(BuildContext context) {
    final split = splitStressByZone(samples);
    return HelioSurfaceCard(
      onTap: split.hasData
          ? () => Get.toNamed(Routes.metric(dayKey, 'stress'))
          : null,
      padding: const EdgeInsets.fromLTRB(
        HelioSpacing.lg,
        HelioSpacing.lg,
        HelioSpacing.lg,
        HelioSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StressZoneSplit(split: split),
          const SizedBox(height: HelioSpacing.lg),
          Text(
            'Stress experienced during sleep.',
            style: HelioTypography.body.copyWith(
              color: Colors.white.withValues(alpha: 0.65),
            ),
          ),
          if (split.hasData) ...[
            const SizedBox(height: HelioSpacing.lg),
            Row(
              children: [
                Text('SEE TRENDS', style: HelioTypography.sectionTitle),
                const SizedBox(width: HelioSpacing.sm),
                const Icon(Icons.arrow_forward, size: 25),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
