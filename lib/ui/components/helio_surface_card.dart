import 'package:flutter/material.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_radii.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';

class HelioSurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final Color? color;
  final bool showBorder;

  const HelioSurfaceCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.color,
    this.showBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    final body = Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(HelioSpacing.lg),
      decoration: BoxDecoration(
        color: color ?? HelioColors.surface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(HelioRadii.card),
        border: showBorder ? Border.all(color: HelioColors.border) : null,
      ),
      // Own Material above the content so list tiles paint ink on top of the card colour.
      child: Material(type: MaterialType.transparency, child: child),
    );
    if (onTap == null) return body;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(HelioRadii.card),
        child: body,
      ),
    );
  }
}
