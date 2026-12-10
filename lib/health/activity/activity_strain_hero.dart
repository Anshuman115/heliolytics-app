import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_score_ring.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/health/metric/metric_catalog.dart';

class ActivityStrainHero extends StatelessWidget {
  const ActivityStrainHero({
    super.key,
    required this.day,
    required this.onTap,
    required this.definition,
  });

  final DayMetric day;
  final VoidCallback onTap;
  final MetricDef definition;

  @override
  Widget build(BuildContext context) {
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
