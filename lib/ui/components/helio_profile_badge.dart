import 'package:flutter/material.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';

class HelioProfileBadge extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const HelioProfileBadge({super.key, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: HelioColors.surfaceElevated,
          shape: BoxShape.circle,
          border: Border.all(
            color: HelioColors.canvasGlow.withValues(alpha: 0.5),
            width: 1.5,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: const TextStyle(
              color: HelioColors.textPrimary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
