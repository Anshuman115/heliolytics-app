import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_primary_button.dart';
import 'package:heliolytics/ui/components/helio_secondary_button.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';

class HelioEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  const HelioEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(HelioSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: HelioColors.textMuted),
            const SizedBox(height: HelioSpacing.lg),
            Text(
              title,
              style: HelioTypography.scoreMedium.copyWith(fontSize: 18),
            ),
            const SizedBox(height: HelioSpacing.sm),
            Text(
              message,
              textAlign: TextAlign.center,
              style: HelioTypography.bodyMuted,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: HelioSpacing.xl),
              HelioPrimaryButton(label: actionLabel!, onPressed: onAction),
            ],
            if (secondaryActionLabel != null && onSecondaryAction != null) ...[
              const SizedBox(height: HelioSpacing.sm),
              HelioSecondaryButton(
                label: secondaryActionLabel!,
                onPressed: onSecondaryAction,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
