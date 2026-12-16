// ignore_for_file: deprecated_member_use

import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// A dashed rounded outline drawn around [child], or around an empty box of
/// the size the parent gives when there is no child.
///
/// Wraps `dotted_border`; the dash and gap are in logical pixels.
class TdDashed extends StatelessWidget {
  const TdDashed({
    super.key,
    required this.color,
    this.child,
    this.radius = TdSize.rCard,
    this.strokeWidth = 1,
    this.dash = 5,
    this.gap = 4,
    this.inset = 0,
    this.overChild = false,
  });

  final Color color;
  final Widget? child;
  final double radius;
  final double strokeWidth;
  final double dash;
  final double gap;

  /// Moves the outline in from the child's edge, so a 1 px stroke at 0.5
  /// stays inside the box.
  final double inset;

  /// Paints the outline over the child rather than under it.
  final bool overChild;

  @override
  Widget build(BuildContext context) {
    return DottedBorder(
      childOnTop: !overChild,
      options: RoundedRectDottedBorderOptions(
        radius: Radius.circular(radius),
        strokeWidth: strokeWidth,
        color: color,
        dashPattern: [dash, gap],
        padding: EdgeInsets.zero,
        borderPadding: EdgeInsets.all(inset),
        stackFit: StackFit.passthrough,
      ),
      child: child ?? const SizedBox.shrink(),
    );
  }
}
