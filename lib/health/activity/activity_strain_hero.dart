import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_score_ring.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/health/data/day_metric.dart';
import 'package:heliolytics/ui/formatters.dart';
import 'package:heliolytics/health/metric/metric_progress.dart';

class ActivityStrainHero extends StatelessWidget {
  const ActivityStrainHero({super.key, required this.day, required this.onTap});

  final DayMetric day;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final load = day.trainingLoad;
    return Center(
      child: HelioScoreRing(
        size: HelioRingSize.hero,
        progress: metricProgress(MetricKind.load, load),
        label: 'Training load',
        value: formatLoad(load),
        color: HelioColors.strainBlue,
        eyebrow: 'HELIOLYTICS',
        showChevron: false,
        onTap: onTap,
      ),
    );
  }
}
