// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';

/// A sans line at one of Pen's sizes.
TextStyle todaySans({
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

/// A card surface of the page: the card fill, the card radius and its
/// padding.
class TodayCard extends StatelessWidget {
  const TodayCard({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.symmetric(
      vertical: TdSize.sp10,
      horizontal: TdSize.sp14,
    ),
    this.gap = TdSize.sp5,
    this.height,
    this.spaceBetween = false,
    this.stretch = true,
    this.radius = TdSize.rCard,
  });

  final List<Widget> children;
  final EdgeInsets padding;
  final double gap;
  final double? height;
  final bool spaceBetween;

  /// Fills the card's width; false lets each child keep its own width.
  final bool stretch;

  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: context.td.card,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Column(
        mainAxisSize: height == null ? MainAxisSize.min : MainAxisSize.max,
        mainAxisAlignment: spaceBetween
            ? MainAxisAlignment.spaceBetween
            : MainAxisAlignment.start,
        crossAxisAlignment: stretch
            ? CrossAxisAlignment.stretch
            : CrossAxisAlignment.start,
        spacing: gap,
        children: children,
      ),
    );
  }
}

/// The small tracked caption above a card's value.
class TodayCaption extends StatelessWidget {
  const TodayCaption(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: todaySans(
      size: TdSize.fsXs,
      weight: TdWeight.fwMedium,
      letterSpacing: TdSize.lsCaps,
      color: context.td.mut,
    ),
  );
}

/// A small dark action chip: `ink` fill, `bg` label, `fs-xs` bold.
class TodayInkChip extends StatelessWidget {
  const TodayInkChip({
    super.key,
    required this.label,
    this.onTap,
    this.roomy = false,
  });

  final String label;
  final VoidCallback? onTap;

  /// The sheet's Done entry draws `fs-caption` in a taller chip.
  final bool roomy;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: roomy
            ? const EdgeInsets.symmetric(
                vertical: TdSize.sp6,
                horizontal: TdSize.sp14,
              )
            : const EdgeInsets.symmetric(
                vertical: TdSize.sp3,
                horizontal: TdSize.sp8,
              ),
        decoration: BoxDecoration(
          color: td.ink,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Text(
          label,
          style: todaySans(
            size: roomy ? TdSize.fsCaption : TdSize.fsXs,
            weight: TdWeight.fwBold,
            color: td.bg,
          ),
        ),
      ),
    );
  }
}

/// One grey bar of a loading skeleton.
class TodaySkeletonBar extends StatelessWidget {
  const TodaySkeletonBar({
    super.key,
    required this.width,
    this.height = TdSize.sp9,
    this.radius = TdSize.rPill,
  });

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: context.td.dl,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

/// The day grid with no data at all: 30 empty slots, 10 per row.
class TodayEmptyDots extends StatelessWidget {
  const TodayEmptyDots({super.key});

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      for (var row = 0; row < 3; row++)
        Row(
          spacing: TdSize.sp8,
          children: [
            for (var column = 0; column < 10; column++)
              const TdDot(kind: DotKind.empty),
          ],
        ),
    ],
  );
}
