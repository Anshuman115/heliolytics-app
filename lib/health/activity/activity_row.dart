import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_radii.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/ui/formatters.dart';

class ActivityRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String duration;
  final String? timeRange;
  final String? kind;
  final DateTime? start;
  final DateTime? end;
  final Color color;
  final VoidCallback? onTap;

  const ActivityRow({
    super.key,
    required this.icon,
    required this.title,
    required this.duration,
    required String timeRange,
    this.kind,
    this.onTap,
  }) : timeRange = timeRange,
       start = null,
       end = null,
       color = HelioColors.strainBlue;

  const ActivityRow.compact({
    super.key,
    required this.icon,
    required this.title,
    required this.duration,
    required DateTime start,
    required DateTime end,
    required this.color,
    this.onTap,
  }) : start = start, end = end, timeRange = null, kind = null;

  bool get compact => start != null;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        Container(
          width: compact ? 52 : 44,
          height: compact ? 56 : 52,
          decoration: BoxDecoration(
            color: color.withValues(alpha: compact ? 0.18 : 0.15),
            borderRadius: BorderRadius.circular(HelioRadii.sm),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: compact ? 20 : 22),
              const SizedBox(height: 2),
              Text(
                duration,
                style: HelioTypography.capsLabel.copyWith(fontSize: 9, color: color),
              ),
            ],
          ),
        ),
        const SizedBox(width: HelioSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title.toUpperCase(),
                style: HelioTypography.capsLabel.copyWith(
                  color: compact ? null : HelioColors.textPrimary,
                  fontSize: 11,
                ),
              ),
              if (!compact) ...[
                const SizedBox(height: 4),
                Text(
                  kind == null ? timeRange! : '$kind · $timeRange',
                  style: HelioTypography.bodyMuted,
                ),
              ],
            ],
          ),
        ),
        if (compact) ...[
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(formatTimeOfDay(start!), style: HelioTypography.bodyMuted),
              Text(formatTimeOfDay(end!), style: HelioTypography.bodyMuted),
            ],
          ),
          const SizedBox(width: HelioSpacing.sm),
          Container(width: 3, height: 36, color: color),
        ] else
          const Icon(Icons.chevron_right, color: HelioColors.textMuted, size: 20),
      ],
    );
    return compact
        ? InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(HelioRadii.sm),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: HelioSpacing.sm),
              child: row,
            ),
          )
        : Padding(
            padding: const EdgeInsets.only(bottom: HelioSpacing.sm),
            child: HelioSurfaceCard(
              onTap: onTap,
              padding: const EdgeInsets.all(HelioSpacing.md),
              child: row,
            ),
          );
  }
}
