import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/health/data/day_bundle.dart';
import 'package:heliolytics/health/data/health_sample.dart';
import 'package:heliolytics/health/data/metric_catalog.dart';
import 'package:heliolytics/ui/formatters.dart';
import 'package:heliolytics/health/sleep/sleep_naps_section.dart';
import 'package:heliolytics/health/sleep/sleep_night_detail_card.dart';

class SleepMetricBody extends StatelessWidget {
  const SleepMetricBody({
    super.key,
    required this.bundle,
    required this.dayKey,
    this.stressSamples = const [],
  });

  final DayBundle bundle;
  final String dayKey;
  final List<HealthSample> stressSamples;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          "Last Night's Sleep",
          style: HelioTypography.scoreMedium.copyWith(fontSize: 26),
        ),
        const SizedBox(height: HelioSpacing.xs),
        Text(
          '${formatSleepComparisonDay(dayKey)} vs. prior 30 days',
          style: HelioTypography.bodyMuted.copyWith(fontSize: 15),
        ),
        const SizedBox(height: HelioSpacing.sm),
        SleepNightDetailCard(bundle: bundle, stressSamples: stressSamples),
        if (bundle.naps.isNotEmpty) ...[
          const SizedBox(height: HelioSpacing.lg),
          SleepNapsSection(naps: bundle.naps),
        ],
        const SizedBox(height: HelioSpacing.sm),
        HelioSurfaceCard(
          padding: const EdgeInsets.all(HelioSpacing.lg),
          child: Text(
            MetricCatalog.byId('sleep')!.detail,
            style: HelioTypography.bodyMuted,
          ),
        ),
      ],
    );
  }
}
