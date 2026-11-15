import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';

class HelioInsightCard extends StatelessWidget {
  const HelioInsightCard({
    super.key,
    required this.title,
    required this.message,
    this.color = HelioColors.surfaceElevated,
    this.messageStyle,
    this.iconSize = 22,
    this.titleColor = HelioColors.textPrimary,
  });
  final String title;
  final String message;
  final Color color;
  final TextStyle? messageStyle;
  final double iconSize;
  final Color titleColor;

  @override
  Widget build(BuildContext context) => HelioSurfaceCard(
    color: color,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.lightbulb_outline,
              color: HelioColors.textSecondary,
              size: iconSize,
            ),
            const SizedBox(width: HelioSpacing.sm),
            Text(
              title,
              style: HelioTypography.sectionTitle.copyWith(
                color: titleColor,
              ),
            ),
            const Spacer(),
            const Icon(Icons.chevron_right, color: HelioColors.textMuted),
          ],
        ),
        const SizedBox(height: HelioSpacing.md),
        Text(message, style: messageStyle ?? HelioTypography.bodyMuted.copyWith(fontSize: 15)),
      ],
    ),
  );
}
