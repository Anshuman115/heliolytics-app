import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/health/data/metric_catalog.dart';
import 'package:heliolytics/health/data/temp_sample.dart';
import 'package:heliolytics/health/metric/metric_stats_row.dart';
import 'package:heliolytics/health/metric/temperature_chart.dart';

class TemperatureMetricSection extends StatelessWidget {
  final List<TempSample> samples;

  const TemperatureMetricSection({super.key, required this.samples});

  @override
  Widget build(BuildContext context) {
    final stats = MetricStats.fromTemp(samples);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MetricStatsRow(stats: stats, unit: '°C'),
        const SizedBox(height: HelioSpacing.md),
        HelioSurfaceCard(
          padding: const EdgeInsets.all(HelioSpacing.sm),
          child: TemperatureChart(samples: samples, height: 280),
        ),
        const SizedBox(height: HelioSpacing.md),
        HelioSurfaceCard(
          padding: const EdgeInsets.all(HelioSpacing.lg),
          child: Text(
            MetricCatalog.byId('temperature')!.detail,
            style: HelioTypography.bodyMuted,
          ),
        ),
      ],
    );
  }
}
