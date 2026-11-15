import 'package:flutter/material.dart';
import 'package:heliolytics/health/metric/metric_catalog.dart';
import 'package:heliolytics/ui/components/helio_score_ring.dart';
import 'package:heliolytics/ui/components/helio_wordmark.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/health/data/day_metric.dart';

class HomePrimaryRings extends StatelessWidget {
  final DayMetric day;
  final void Function(String metricId) onRingTap;

  const HomePrimaryRings({
    super.key,
    required this.day,
    required this.onRingTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        top: HelioSpacing.lg,
        bottom: HelioSpacing.lg,
      ),
      child: Column(
        children: [
          const HelioWordmark(),
          const SizedBox(height: HelioSpacing.lg),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final id in const ['sleep', 'readiness', 'load'])
                Expanded(child: _ring(MetricCatalog.byId(id)!)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _ring(MetricDef definition) {
    return Center(
      child: HelioScoreRing(
        size: HelioRingSize.triple,
        progress: definition.progress(day),
        label: definition.ringTitle,
        value: definition.ringValue(day),
        color: definition.displayColor(day),
        onTap: () => onRingTap(definition.id),
      ),
    );
  }
}
