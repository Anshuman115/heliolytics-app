import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:heliolytics/viaduct/routes/app_routes.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/health/data/day_metric.dart';
import 'package:heliolytics/health/metric/metric_catalog.dart';

class HealthSignalRow extends StatelessWidget {
  const HealthSignalRow({
    super.key,
    required this.dayKey,
    required this.definition,
    required this.day,
    this.last = false,
  });
  final String dayKey;
  final MetricDef definition;
  final DayMetric day;
  final bool last;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => Get.toNamed(Routes.metric(dayKey, definition.id)),
    child: Container(
      padding: const EdgeInsets.symmetric(
        horizontal: HelioSpacing.lg,
        vertical: HelioSpacing.md,
      ),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: HelioColors.border)),
      ),
      child: Row(
        children: [
          Expanded(child: Text(definition.signalTitle, style: HelioTypography.body)),
          Text(
            '${definition.summaryValue(day)} ${definition.unit}',
            style: HelioTypography.body.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(width: HelioSpacing.sm),
          const Icon(
            Icons.chevron_right,
            size: 18,
            color: HelioColors.textMuted,
          ),
        ],
      ),
    ),
  );
}
