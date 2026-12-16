// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';

/// A card of the Workout summary: the card fill, its radius, padding and gap.
class WorkoutCard extends StatelessWidget {
  const WorkoutCard({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.symmetric(
      horizontal: TdSize.sp18,
      vertical: TdSize.sp12,
    ),
    this.gap = TdSize.sp8,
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

/// The caption that opens a card or names a hero number.
class WorkoutCaption extends StatelessWidget {
  const WorkoutCaption(this.text, {super.key, this.color}) : caps = true;

  /// A unit or a line of lower-case copy; OpenPencil draws it without tracking.
  const WorkoutCaption.plain(this.text, {super.key, this.color}) : caps = false;

  final String text;

  /// Overrides the muted caption colour.
  final Color? color;

  /// Draws the wide tracking OpenPencil gives an all-caps caption.
  final bool caps;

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
        color: color ?? context.td.mut,
        letterSpacing: caps ? TdSize.lsCaps : 0,
        height: 14 / TdSize.fsCaption,
      ),
    );
  }
}

/// A card's head: its caption and an optional right-hand value or action.
class WorkoutCardHead extends StatelessWidget {
  const WorkoutCardHead({
    super.key,
    required this.caption,
    this.value,
    this.trailing,
  });

  final String caption;

  /// The small muted value OpenPencil sets on the right, e.g. `8 of 9 done`.
  final String? value;

  /// A richer right-hand slot, e.g. a pill or a link.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: WorkoutCaption(caption)),
        if (value != null)
          Text(
            value!,
            maxLines: 1,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsXs,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 13 / TdSize.fsXs,
            ),
          ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// A small muted value on a card head's right, e.g. `Climb 42 m`.
class WorkoutHeadValue extends StatelessWidget {
  const WorkoutHeadValue(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsXs,
        fontWeight: TdWeight.fwRegular,
        color: context.td.mut,
        height: 13 / TdSize.fsXs,
      ),
    );
  }
}

/// The card's right-hand link: a caption with a chevron.
class WorkoutLink extends StatelessWidget {
  const WorkoutLink({super.key, required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp2,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              color: colors.ink,
              height: 14 / TdSize.fsCaption,
            ),
          ),
          Icon(TdIcons.chevronRight, size: TdSize.sp14, color: colors.ink),
        ],
      ),
    );
  }
}

/// The 15 px info entry OpenPencil draws on the Load and heart-rate drop heads.
class WorkoutInfoButton extends StatelessWidget {
  const WorkoutInfoButton({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: TdSize.sp15,
        height: TdSize.sp15,
        child: Icon(TdIcons.info, size: TdSize.sp15, color: context.td.mut),
      ),
    );
  }
}

/// One stat tile: a caption, a value and an optional unit.
class WorkoutStat {
  const WorkoutStat({
    required this.label,
    required this.value,
    this.unit,
    this.missing = false,
  });

  final String label;
  final String value;
  final String? unit;

  /// Draws the value in the dim tone, as OpenPencil draws a missing reading.
  final bool missing;
}

/// The four-column row of stat tiles.
class WorkoutStatRow extends StatelessWidget {
  const WorkoutStatRow({super.key, required this.stats});

  final List<WorkoutStat> stats;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: TdSize.sp8,
      children: [
        for (final stat in stats) Expanded(child: WorkoutStatTile(stat: stat)),
      ],
    );
  }
}

/// One stat tile: the well fill, the 10 px caption, the value and its unit.
class WorkoutStatTile extends StatelessWidget {
  const WorkoutStatTile({super.key, required this.stat});

  final WorkoutStat stat;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp10,
        vertical: TdSize.sp9,
      ),
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rXl),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp1,
        children: [
          Text(
            stat.label,
            maxLines: 1,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsXs,
              fontWeight: TdWeight.fwMedium,
              color: colors.mut,
              height: 13 / TdSize.fsXs,
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              stat.value,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsValue,
                fontWeight: TdWeight.fwBold,
                color: stat.missing ? colors.dim : colors.ink,
                height: 24 / TdSize.fsValue,
                leadingDistribution: TextLeadingDistribution.even,
              ),
            ),
          ),
          if (stat.unit != null)
            Text(
              stat.unit!,
              maxLines: 1,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTiny,
                fontWeight: TdWeight.fwRegular,
                color: colors.dim,
                height: 11 / TdSize.fsTiny,
              ),
            ),
        ],
      ),
    );
  }
}

/// A loading bar in the `well` tone.
class WorkoutSkeletonBar extends StatelessWidget {
  const WorkoutSkeletonBar({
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

/// OpenPencil's tracked all-caps caption, for heads that are not a card caption.
class WorkoutTinyCaps extends StatelessWidget {
  const WorkoutTinyCaps(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsXs,
        fontWeight: TdWeight.fwMedium,
        color: context.td.mut,
        letterSpacing: 0.8,
        height: 13 / TdSize.fsXs,
      ),
    );
  }
}
