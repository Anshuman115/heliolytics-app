import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_score_ring.dart';
import 'package:heliolytics/health/data/day_metric.dart';
import 'package:heliolytics/health/metric/metric_catalog.dart';

class ActivityStrainHero extends StatelessWidget {
  const ActivityStrainHero({super.key, required this.day, required this.onTap});

  final DayMetric day;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final definition = MetricCatalog.byId('load')!;
    return Center(
      child: HelioScoreRing(
        size: HelioRingSize.hero,
        progress: definition.progress(day),
        label: definition.title,
        value: definition.summaryValue(day),
        color: definition.displayColor(day),
        onTap: onTap,
      ),
    );
  }
}
