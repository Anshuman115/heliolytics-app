import 'package:flutter/material.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/health/metric/metric_catalog.dart';

class ScalarMetricSection extends StatelessWidget {
  const ScalarMetricSection({
    super.key,
    required this.definition,
    required this.bundle,
  });

  final MetricDef definition;
  final DayBundle bundle;

  @override
  Widget build(BuildContext context) {
    final value = definition.scalarValue(bundle.day);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(definition.scalarLabel, style: HelioTypography.capsLabel),
        const SizedBox(height: HelioSpacing.xs),
        Text(
          value ?? 'No reading',
          style: HelioTypography.scoreLarge.copyWith(
            fontSize: 36,
            color: value == null ? HelioColors.textMuted : definition.color,
          ),
        ),
      ],
    );
  }

}
