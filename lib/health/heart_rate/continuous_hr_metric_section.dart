import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_metric_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/health/data/day_metric.dart';
import 'package:heliolytics/health/heart_rate/hr_sample.dart';
import 'package:heliolytics/health/data/metric_catalog.dart';
import 'package:heliolytics/ui/formatters.dart';
import 'package:heliolytics/health/heart_rate/hr_chart_samples.dart';
import 'package:heliolytics/health/metric/metric_stats_row.dart';
import 'package:heliolytics/health/metric/minute_series_chart.dart';

class ContinuousHrMetricSection extends StatelessWidget {
  final DayMetric? day;
  final List<HeartRateSample> samples;

  const ContinuousHrMetricSection({
    super.key,
    required this.day,
    required this.samples,
  });

  @override
  Widget build(BuildContext context) {
    final stats = MetricStats.fromHeartRate(samples);
    final latest = samples.isEmpty ? null : samples.last;
    final resting = day?.restingHr?.round().toString();
    final value = latest?.bpm.toString() ?? resting ?? '—';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Text(
            value,
            style: HelioTypography.scoreMedium.copyWith(
              fontSize: 48,
              color: HelioMetricColors.restingHr,
            ),
          ),
        ),
        if (latest != null)
          Center(
            child: Text(
              'Latest at ${formatChartTime(latest.sampledAt)}',
              style: HelioTypography.bodyMuted,
            ),
          ),
        const SizedBox(height: HelioSpacing.lg),
        MetricStatsRow(stats: stats, unit: 'bpm'),
        const SizedBox(height: HelioSpacing.md),
        HelioSurfaceCard(
          padding: const EdgeInsets.all(HelioSpacing.sm),
          child: samples.isEmpty
              ? Text(
                  MetricCatalog.byId('continuous_hr')!.detail,
                  style: HelioTypography.bodyMuted,
                )
              : MinuteSeriesChart(
                  samples: heartRateAsChartSamples(samples),
                  color: HelioMetricColors.restingHr,
                  unit: 'bpm',
                  height: 280,
                  maxPoints: 1200,
                  showDots: false,
                ),
        ),
        const SizedBox(height: HelioSpacing.md),
        HelioSurfaceCard(
          padding: const EdgeInsets.all(HelioSpacing.lg),
          child: Text(
            MetricCatalog.byId('continuous_hr')!.detail,
            style: HelioTypography.bodyMuted,
          ),
        ),
      ],
    );
  }
}
