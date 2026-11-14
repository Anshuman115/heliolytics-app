import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/ui/components/helio_loading.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/health/data/day_bundle_provider.dart';
import 'package:heliolytics/health/data/metric_trend_provider.dart';
import 'package:heliolytics/health/monitor/health_monitor_readings.dart';
import 'package:heliolytics/health/monitor/health_metric_grid.dart';
import 'package:heliolytics/health/data/health_data_refresh_coordinator.dart';
import 'package:heliolytics/ui/error_view.dart';

/// Home health grid built from the selected day's bundle only.
class HomeHealthScoresSection extends ConsumerWidget {
  final String dayKey;

  const HomeHealthScoresSection({super.key, required this.dayKey});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bundleAsync = ref.watch(dayBundleProvider(dayKey));
    final history = ref.watch(metricComparisonProvider(dayKey));

    if (bundleAsync.isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: HelioSpacing.xl),
        child: HelioLoading(message: 'Loading health scores…'),
      );
    }
    final bundle = bundleAsync.valueOrNull;
    if (bundle == null || bundle.day == null) return const SizedBox.shrink();

    return history.when(
      loading: () => const HelioLoading(message: 'Loading health scores…'),
      error: (error, _) => ErrorView(
        error: error,
        onRetry: () => ref.read(healthDataRefreshCoordinatorProvider).refreshDay(dayKey),
      ),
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
