// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';

/// One plus or minus button of a stepper: an icon on a filled square or
/// circle.
///
/// A null [onTap] leaves the button untappable and draws it disabled: the
/// icon dimmed, or the whole button at 40 % when [fadeWhenDisabled] is set.
class TdStepper extends StatelessWidget {
  const TdStepper({
    super.key,
    required this.icon,
    required this.onTap,
    required this.size,
    required this.iconSize,
    this.radius,
    this.onCard = false,
    this.fadeWhenDisabled = false,
  });

  final IconData icon;
  final VoidCallback? onTap;

  /// The button's side.
  final double size;

  final double iconSize;

  /// The corner radius; null draws a circle.
  final double? radius;

  /// Fills the button with the card colour rather than the well colour, for
  /// a stepper that sits on a well surface.
  final bool onCard;

  final bool fadeWhenDisabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final button = TdTap(
      control: true,
      label: icon == TdIcons.minus ? 'Less' : 'More',
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: onCard ? colors.card : colors.well,
          shape: radius == null ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: radius == null ? null : BorderRadius.circular(radius!),
        ),
        child: Icon(
          icon,
          size: iconSize,
          color: onTap == null && !fadeWhenDisabled ? colors.dim : colors.ink,
        ),
      ),
    );
    return onTap == null && fadeWhenDisabled
        ? Opacity(opacity: 0.4, child: button)
        : button;
  }
}
