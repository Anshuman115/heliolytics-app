// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';

/// The two fills of a round live control button.
enum RoundControlFill { accent, ink }

/// The 92 px labelled control of the live workout bottom row: a round button
/// with its caption under it.
class TdRoundControl extends StatelessWidget {
  const TdRoundControl({
    super.key,
    required this.fill,
    required this.icon,
    required this.iconSize,
    required this.size,
    required this.label,
    this.radius = TdSize.rPill,
    this.onTap,
  });

  /// The square's side; OpenPencil draws 60 and 76.
  final double size;

  final RoundControlFill fill;
  final double radius;
  final IconData icon;
  final double iconSize;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final (background, foreground) = switch (fill) {
      RoundControlFill.accent => (colors.ac, colors.onac),
      RoundControlFill.ink => (colors.ink, colors.bg),
    };
    return TdTap(
      onTap: onTap,
      child: SizedBox(
        width: 92,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: TdSize.sp6,
          children: [
            Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(radius),
              ),
              child: Icon(icon, size: iconSize, color: foreground),
            ),
            Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwBold,
                color: colors.mut,
                height: 14 / TdSize.fsCaption,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
