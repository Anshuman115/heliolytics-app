// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// The raised card surface: the card fill with the [TdSize.rCard] corners.
///
/// The sizing, padding and alignment arguments are a [Container]'s.
class TdCard extends StatelessWidget {
  const TdCard({
    super.key,
    this.child,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.alignment,
    this.color,
    this.border,
    this.clipBehavior = Clip.none,
  });

  final Widget? child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final AlignmentGeometry? alignment;

  /// Overrides the card fill, e.g. the ink card or an accent state.
  final Color? color;

  final BoxBorder? border;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      margin: margin,
      padding: padding,
      alignment: alignment,
      clipBehavior: clipBehavior,
      decoration: BoxDecoration(
        color: color ?? context.td.card,
        border: border,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: child,
    );
  }
}
