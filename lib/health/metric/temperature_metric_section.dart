import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/health/metric/metric_catalog.dart';
import 'package:heliolytics/health/data/temp_sample.dart';
import 'package:heliolytics/health/metric/metric_stats_row.dart';
import 'package:heliolytics/health/metric/minute_series_chart.dart';
import 'package:heliolytics/health/data/health_sample.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';

class TemperatureMetricSection extends StatelessWidget {
  final List<TempSample> samples;

  const TemperatureMetricSection({super.key, required this.samples});

  @override
  Widget build(BuildContext context) {
    final stats = MetricStats.fromTemp(samples);
    final definition = MetricCatalog.byId('temperature')!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MetricStatsRow(stats: stats, definition: definition),
        const SizedBox(height: HelioSpacing.md),
        HelioSurfaceCard(
          padding: const EdgeInsets.all(HelioSpacing.sm),
          child: samples.isEmpty
              ? const Text('No minute temperature data for this day.')
              : MinuteSeriesChart(
                  samples: [
                    for (final sample in samples)
                      HealthSample(
                        metric: 'temperature',
                        dayKey: sample.dayKey,
                        sampledAt: sample.sampledAt,
                        value: sample.celsius,
                      ),
                  ],
                  color: HelioColors.temperature,
                  definition: definition,
                  height: 280,
                  showDots: false,
                ),
        ),
      ],
    );
  }
}
