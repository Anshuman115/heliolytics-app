import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/health/data/metric_trend_provider.dart';
import 'package:heliolytics/health/monitor/health_monitor_readings.dart';
import 'package:heliolytics/health/monitor/health_metric_grid.dart';
import 'package:heliolytics/health/day_async_body.dart';

class HomeHealthScoresSection extends ConsumerWidget {
  final String dayKey;
  final DayBundle bundle;

  const HomeHealthScoresSection({
    super.key,
    required this.dayKey,
    required this.bundle,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (bundle.day == null) return const SizedBox.shrink();
    return DayAsyncBody(
      dayKey: dayKey,
      value: ref.watch(metricComparisonProvider(dayKey)),
      scrollable: false,
      data: (allDays) {
        final readings = buildHomeHealthReadings(
          bundle: bundle,
          allDays: allDays,
        );
        if (readings.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('HEALTH SCORES', style: HelioTypography.sectionTitle),
            const SizedBox(height: HelioSpacing.md),
            HealthMetricGrid(readings: readings, dayKey: dayKey),
          ],
        );
      },
    );
  }
}
