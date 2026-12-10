import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/health_sample.dart';
import 'package:heliolytics/health/metric/metric_catalog.dart';
import 'package:heliolytics/health/metric/metric_stats_row.dart';
import 'package:heliolytics/health/metric/minute_series_chart.dart';

class MetricSeriesSection extends StatelessWidget {
  final MetricDef definition;
  final DayMetric? day;
  final List<HealthSample> samples;

  const MetricSeriesSection({
    super.key,
    required this.definition,
    required this.day,
    required this.samples,
  });

  @override
  Widget build(BuildContext context) {
    final stats = MetricStats.fromSamples(samples);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('AVERAGE', style: HelioTypography.capsLabel),
        const SizedBox(height: HelioSpacing.xs),
        Text(
          _average(stats.avg),
          style: HelioTypography.scoreLarge.copyWith(fontSize: 36),
        ),
        const SizedBox(height: HelioSpacing.lg),
        if (samples.isNotEmpty) ...[
          MetricStatsRow(
            stats: stats,
            definition: definition,
            includeAverage: false,
          ),
          const SizedBox(height: HelioSpacing.md),
          HelioSurfaceCard(
            padding: const EdgeInsets.all(HelioSpacing.sm),
            child: MinuteSeriesChart(
              samples: [
                for (final sample in samples)
                  (sampledAt: sample.sampledAt, value: sample.value),
              ],
              color: definition.color,
              definition: definition,
              height: 220,
              maxPoints: 480,
            ),
          ),
        ] else
          HelioSurfaceCard(
            padding: const EdgeInsets.all(HelioSpacing.lg),
            child: Text(
              'Daily summary available. Minute samples were not recorded for this day.',
              style: HelioTypography.bodyMuted,
            ),
          ),
      ],
    );
  }

  String _average(double? value) {
    if (value == null) return definition.scalarValue(day) ?? '—';
    return definition.formatValue(value);
  }

}
