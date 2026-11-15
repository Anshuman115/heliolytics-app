import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heliolytics/app/routes.dart';
import 'package:heliolytics/health/data/day_metric.dart';
import 'package:heliolytics/health/data/detail_metrics_provider.dart';
import 'package:heliolytics/strap/live_hr/live_hr_provider.dart';
import 'package:heliolytics/health/heart_rate/heart_rate_bpm_hero.dart';

class HeartRateSummary extends ConsumerWidget {
  const HeartRateSummary({super.key, required this.day, required this.dayKey});

  final DayMetric? day;
  final String dayKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveHrProvider);
    final detail = ref.watch(detailMetricsProvider(dayKey)).valueOrNull;
    final heartRate = detail?.heartRateFor(dayKey) ?? const [];
    final latest = heartRate.isEmpty ? null : heartRate.last;
    final isLive = live.isLive && live.bpm != null;
    final resting = day?.restingHr?.round();
    final bpm = isLive ? live.bpm : (latest?.bpm ?? resting);

    return GestureDetector(
      onTap: () => context.push(Routes.metric(dayKey, 'continuous_hr')),
      child: HeartRateBpmHero(
        bpm: bpm,
        label: isLive
            ? 'LIVE BPM'
            : latest != null
            ? 'LATEST BPM'
            : resting != null
            ? 'RESTING BPM'
            : 'NO DATA',
        at: isLive ? live.sampledAt : latest?.sampledAt,
        isLive: isLive,
      ),
    );
  }
}
