// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// A Pen card: the `card` fill, the card radius and the frame's own padding
/// and gap.
class ActivityCard extends StatelessWidget {
  const ActivityCard({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.symmetric(
      horizontal: TdSize.sp18,
      vertical: TdSize.sp12,
    ),
    this.gap = TdSize.sp4,
  });

  final List<Widget> children;
  final EdgeInsets padding;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: context.td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: gap,
        children: children,
      ),
    );
  }
}

/// The caption that opens a card: 11 px medium, tracked wide, `mut`.
class ActivityCaption extends StatelessWidget {
  const ActivityCaption(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsCaption,
        fontWeight: TdWeight.fwMedium,
        color: context.td.mut,
        letterSpacing: TdSize.lsCaps,
      ),
    );
  }
}

/// The Pen's handwritten note. Only states whose copy follows from the data
/// draw one; it sits at the content's left unless the frame centres it.
class ActivityNote extends StatelessWidget {
  const ActivityNote(this.text, {super.key, this.centered = false});

  final String text;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final note = Text(
      text,
      style: TextStyle(
        fontFamily: TdFont.fontHand,
        fontSize: TdSize.fsHand,
        fontWeight: TdWeight.fwSemibold,
        color: context.td.acx,
        height: 30 / TdSize.fsHand,
      ),
    );
    return centered ? Center(child: note) : note;
  }
}

/// The outlined block Pen uses for a missing part of a card: an icon, a line
/// and a dim explanation.
class ActivityEmptyBlock extends StatelessWidget {
  const ActivityEmptyBlock({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  // Pen draws the block 104 px high with its content centred; the export's
  // inner text boxes are shorter than the block.
  static const double _height = TdSize.sp40 * 2 + TdSize.sp24;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      height: _height,
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp14,
        vertical: TdSize.sp8,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(TdSize.rXl),
        border: Border.all(
          color: colors.df,
          width: TdSize.sp1,
          strokeAlign: BorderSide.strokeAlignCenter,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: TdSize.sp5,
        children: [
          Icon(icon, size: TdSize.sp22, color: colors.dim),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBody,
              fontWeight: TdWeight.fwBold,
              color: colors.mut,
              height: 18 / TdSize.fsBody,
            ),
          ),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwRegular,
              color: colors.dim,
              height: 14 / TdSize.fsCaption,
            ),
          ),
        ],
      ),
    );
  }
}

/// A loading bar in the `well` tone.
class ActivitySkeletonBar extends StatelessWidget {
  const ActivitySkeletonBar({
    super.key,
    required this.width,
    required this.height,
  });

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.td.well,
        borderRadius: BorderRadius.circular(TdSize.rSm),
      ),
    );
  }
}
