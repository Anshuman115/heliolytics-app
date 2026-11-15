import 'package:flutter/material.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';

class HelioDateNav extends StatelessWidget {
  final String label;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final bool emphasize;
  final VoidCallback? onDateTap;

  const HelioDateNav({
    super.key,
    required this.label,
    this.onPrev,
    this.onNext,
    this.emphasize = false,
    this.onDateTap,
  });

  @override
  Widget build(BuildContext context) {
    final controls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _arrow(Icons.chevron_left, onPrev),
        GestureDetector(onTap: onDateTap, child: _labelBox()),
        _arrow(Icons.chevron_right, onNext),
      ],
    );
    if (!emphasize) return controls;
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: HelioColors.surfaceElevated.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(18),
      ),
      child: controls,
    );
  }

  Widget _labelBox() {
    final text = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        label,
        maxLines: 1,
        textAlign: TextAlign.center,
        style: HelioTypography.capsLabel.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          color: HelioColors.textPrimary,
        ),
      ),
    );
    if (!emphasize) return SizedBox(width: 132, child: text);
    return Container(
      width: 112,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: HelioColors.surface.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(16),
      ),
      child: text,
    );
  }

  Widget _arrow(IconData icon, VoidCallback? onTap) {
    return SizedBox(
      width: 32,
      height: 48,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Icon(
          icon,
          size: 28,
          color: onTap == null
              ? HelioColors.textMuted
              : HelioColors.textPrimary,
        ),
      ),
    );
  }
}
