import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_radii.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';

class ActivityListRow extends StatelessWidget {
  const ActivityListRow({
    super.key,
    required this.icon,
    required this.title,
    required this.duration,
    required this.timeRange,
    required this.kind,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String duration;
  final String timeRange;
  final String kind;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: HelioSpacing.sm),
    child: HelioSurfaceCard(
      onTap: onTap,
      padding: const EdgeInsets.all(HelioSpacing.md),
      child: Row(
        children: [
          _ActivityIdentity(
            icon: icon,
            title: title,
            duration: duration,
            color: HelioColors.strainBlue,
            subtitle: '$kind · $timeRange',
          ),
          const Icon(Icons.chevron_right, color: HelioColors.textMuted, size: 20),
        ],
      ),
    ),
  );
}

class ActivityCompactRow extends StatelessWidget {
  const ActivityCompactRow({
    super.key,
    required this.icon,
    required this.title,
    required this.duration,
    required this.start,
    required this.end,
    required this.color,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String duration;
  final DateTime start;
  final DateTime end;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(HelioRadii.sm),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: HelioSpacing.sm),
      child: Row(
        children: [
          _ActivityIdentity(
            icon: icon,
            title: title,
            duration: duration,
            color: color,
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(formatTimeOfDay(start), style: HelioTypography.bodyMuted),
              Text(formatTimeOfDay(end), style: HelioTypography.bodyMuted),
            ],
          ),
          const SizedBox(width: HelioSpacing.sm),
          Container(width: 3, height: 36, color: color),
        ],
      ),
    ),
  );
}

class _ActivityIdentity extends StatelessWidget {
  const _ActivityIdentity({
    required this.icon,
    required this.title,
    required this.duration,
    required this.color,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String duration;
  final Color color;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Row(
      children: [
        Container(
          width: subtitle == null ? 52 : 44,
          height: subtitle == null ? 56 : 52,
          decoration: BoxDecoration(
            color: color.withValues(alpha: subtitle == null ? 0.18 : 0.15),
            borderRadius: BorderRadius.circular(HelioRadii.sm),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: subtitle == null ? 20 : 22),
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
                  color: subtitle == null ? null : HelioColors.textPrimary,
                  fontSize: 11,
                ),
              ),
              if (subtitle case final subtitle?) ...[
                const SizedBox(height: 4),
                Text(subtitle, style: HelioTypography.bodyMuted),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}
