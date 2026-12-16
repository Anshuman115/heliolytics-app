// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// The sans style the Night page draws its text with.
TextStyle nightSans({
  required double size,
  required Color color,
  FontWeight weight = TdWeight.fwRegular,
  double? letterSpacing,
  double? height,
}) => TextStyle(
  fontFamily: TdFont.fontSans,
  fontSize: size,
  fontWeight: weight,
  color: color,
  letterSpacing: letterSpacing,
  height: height,
);

/// The small caps heading OpenPencil puts on top of a card.
TextStyle nightCaption(BuildContext context) => nightSans(
  size: TdSize.fsCaption,
  weight: TdWeight.fwMedium,
  color: context.td.mut,
  letterSpacing: TdSize.lsCaps,
  height: 14 / TdSize.fsCaption,
);

/// A card surface of the page: the card fill, the card radius and its padding.
class NightCard extends StatelessWidget {
  const NightCard({
    super.key,
    required this.children,
    this.gap = TdSize.sp4,
    this.padding = const EdgeInsets.symmetric(
      vertical: TdSize.sp18,
      horizontal: TdSize.sp20,
    ),
  });

  final List<Widget> children;
  final double gap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: context.td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: gap,
        children: children,
      ),
    );
  }
}

/// The dashed grey placeholder OpenPencil draws for a missing timeline or reading:
/// [count] equal bars separated by [gap], filling the row.
class NightDashes extends StatelessWidget {
  const NightDashes({
    super.key,
    required this.count,
    required this.height,
    required this.radius,
    this.gap = TdSize.sp4,
  });

  final int count;
  final double height;
  final double radius;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      height: height,
      child: Row(
        spacing: gap,
        children: [
          for (var index = 0; index < count; index++)
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.dl,
                  borderRadius: BorderRadius.circular(radius),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
