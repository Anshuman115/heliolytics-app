import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/health/metric/metric_catalog.dart';
import 'package:heliolytics/health/data/detail_metrics_provider.dart';
import 'package:heliolytics/app/modules/strap/controllers/live_hr_provider.dart';
import 'package:heliolytics/app/core/utils/hr_chart_samples.dart';
import 'package:heliolytics/health/metric/metric_stats_row.dart';
import 'package:heliolytics/health/metric/minute_series_chart.dart';

class HeartRateDaySection extends ConsumerWidget {
  final String dayKey;
  final MetricDef definition;

  const HeartRateDaySection({
    super.key,
    required this.dayKey,
    required this.definition,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveHrProvider);
    final detail = ref.watch(detailMetricsProvider(dayKey)).valueOrNull;
    final hr = detail?.heartRateFor(dayKey) ?? const [];
    final isLive = live.isLive && live.bpm != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionHeader(),
        const SizedBox(height: HelioSpacing.md),
        if (isLive && live.recentSamples.isNotEmpty) ...[
          _liveMiniChart(live),
          const SizedBox(height: HelioSpacing.md),
        ],
        if (hr.isEmpty && !isLive)
          HelioSurfaceCard(
            padding: const EdgeInsets.all(HelioSpacing.lg),
            child: Text(
              'No minute heart rate for this day. Strap type 0x01 records one '
              'value per measured minute; gaps mean nothing was measured.',
              style: HelioTypography.bodyMuted,
            ),
          )
        else if (hr.isNotEmpty) ...[
          MetricStatsRow(stats: MetricStats.fromHeartRate(hr), definition: definition),
          const SizedBox(height: HelioSpacing.sm),
          HelioSurfaceCard(
            padding: const EdgeInsets.all(HelioSpacing.sm),
            child: MinuteSeriesChart(
              samples: heartRateChartPoints(hr),
              color: HelioColors.restingHr,
              definition: definition,
              height: 220,
              maxPoints: 900,
              showDots: false,
            ),
          ),
        ],
      ],
    );
  }

  Widget _sectionHeader() {
    return Row(
      children: [
        Text('MINUTE HEART RATE (0x01)', style: HelioTypography.sectionTitle),
        const SizedBox(width: HelioSpacing.sm),
        const Icon(Icons.info_outline, size: 14, color: HelioColors.textMuted),
      ],
    );
  }

  Widget _liveMiniChart(LiveHrState live) {
    final samples = [
      for (final sample in live.recentSamples)
        (sampledAt: sample.at, value: sample.bpm.toDouble()),
    ];
    return HelioSurfaceCard(
      padding: const EdgeInsets.all(HelioSpacing.sm),
      child: MinuteSeriesChart(
        samples: samples,
        color: HelioColors.restingHr,
        definition: definition,
        height: 100,
        maxPoints: live.recentSamples.length,
        showDots: true,
      ),
    );
  }
}
