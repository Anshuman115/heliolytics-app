import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/hr_sample.dart';
import 'package:heliolytics/health/metric/metric_catalog.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/core/utils/hr_chart_samples.dart';
import 'package:heliolytics/health/metric/metric_stats_row.dart';
import 'package:heliolytics/health/metric/minute_series_chart.dart';

class ContinuousHrMetricSection extends StatelessWidget {
  final DayMetric? day;
  final List<HeartRateSample> samples;
  final MetricDef definition;

  const ContinuousHrMetricSection({
    super.key,
    required this.day,
    required this.samples,
    required this.definition,
  });

  @override
  Widget build(BuildContext context) {
    final stats = MetricStats.fromHeartRate(samples);
    final reading = resolveHeartRate(day: day, samples: samples);
    final value = reading.bpm?.toString() ?? '—';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Text(
            value,
            style: HelioTypography.scoreMedium.copyWith(
              fontSize: 48,
              color: HelioColors.restingHr,
            ),
          ),
        ),
        if (reading.at != null)
          Center(
            child: Text(
              'Latest at ${formatChartTime(reading.at!)}',
              style: HelioTypography.bodyMuted,
            ),
          ),
        const SizedBox(height: HelioSpacing.lg),
        MetricStatsRow(stats: stats, definition: definition),
        const SizedBox(height: HelioSpacing.md),
        if (samples.isNotEmpty)
          HelioSurfaceCard(
            padding: const EdgeInsets.all(HelioSpacing.sm),
            child: MinuteSeriesChart(
              samples: heartRateChartPoints(samples),
              color: HelioColors.restingHr,
              definition: definition,
              height: 280,
              maxPoints: 1200,
              showDots: false,
            ),
          ),
      ],
    );
  }
}
