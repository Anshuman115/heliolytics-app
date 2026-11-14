import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_score_ring.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/health/data/day_metric.dart';
import 'package:heliolytics/health/data/metric_catalog.dart';

class MetricDetailHero extends StatelessWidget {
  const MetricDetailHero({
    super.key,
    required this.definition,
    required this.day,
  });

  final MetricDef definition;
  final DayMetric day;

  @override
  Widget build(BuildContext context) {
    final color = definition.displayColor(day);
    return Padding(
      padding: const EdgeInsets.only(bottom: HelioSpacing.xl),
      child: Center(
        child: HelioScoreRing(
          size: HelioRingSize.heroXl,
          progress: definition.progress(day) ?? 0,
          label: definition.title,
          value: definition.summaryValue(day),
          color: color,
          eyebrow: 'HELIOLYTICS',
          showChevron: false,
        ),
      ),
    );
  }

}
