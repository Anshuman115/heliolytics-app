// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';

/// The outline of a quiet button that stands on the page and not on a card:
/// in light its fill is almost the page colour. Dark needs none.
class TdPageOutline extends StatelessWidget {
  const TdPageOutline({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (Theme.of(context).brightness == Brightness.dark) return child;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: Border.all(color: context.td.mut),
        borderRadius: BorderRadius.circular(TdSize.rButton),
      ),
      child: child,
    );
  }
}
