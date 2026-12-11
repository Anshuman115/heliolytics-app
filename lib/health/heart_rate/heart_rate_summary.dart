import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/health/data/detail_metrics_provider.dart';
import 'package:heliolytics/app/modules/strap/controllers/live_hr_provider.dart';
import 'package:heliolytics/health/heart_rate/heart_rate_bpm_hero.dart';
import 'package:heliolytics/app/core/utils/hr_chart_samples.dart';
import 'package:heliolytics/app/core/widgets/components/td_nav.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';

class HeartRateSummary extends ConsumerWidget {
  const HeartRateSummary({super.key, required this.day, required this.dayKey});

  final DayMetric? day;
  final String dayKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveHrProvider);
    final detail = ref.watch(detailMetricsProvider(dayKey)).valueOrNull;
    final heartRate = detail?.heartRateFor(dayKey) ?? const [];
    final reading = resolveHeartRate(
      day: day,
      samples: heartRate,
      liveBpm: live.isLive ? live.bpm : null,
      liveAt: live.sampledAt,
    );

    return GestureDetector(
      onTap: () => Get.find<ShellNavController>().open(
        NavTab.trends,
        metric: 'continuous_hr',
        dayKey: dayKey,
      ),
      child: HeartRateBpmHero(
        bpm: reading.bpm,
        label: reading.label,
        at: reading.at,
        isLive: reading.isLive,
      ),
    );
  }
}
