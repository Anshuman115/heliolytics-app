import 'package:flutter/material.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/health/metric/metric_catalog.dart';

class MetricTrendHeader extends StatelessWidget {
  const MetricTrendHeader({super.key, required this.definition});

  final MetricDef definition;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(definition.icon, color: HelioColors.textSecondary, size: 22),
        const SizedBox(width: HelioSpacing.sm),
        Expanded(
          child: Text(
            definition.trendTitle.toUpperCase(),
            style: HelioTypography.sectionTitle.copyWith(
              color: HelioColors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }

}
