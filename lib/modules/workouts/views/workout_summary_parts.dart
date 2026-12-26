// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/text_width.dart';
import 'package:heliolytics/modules/workouts/views/workout_ends_row.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_copy.dart';
import 'package:heliolytics/modules/workouts/views/workout_tiles.dart';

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
    return TdCard(
      padding: padding,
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
    final large = tdLargeText(context);
    return Text(
      text,
      maxLines: large ? null : 1,
      overflow: large ? null : TextOverflow.ellipsis,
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

/// A card's head: its caption and an optional right-hand action, which moves
/// under the caption when the two do not fit.
class WorkoutCardHead extends StatelessWidget {
  const WorkoutCardHead({super.key, required this.caption, this.trailing});

  final String caption;

  /// A richer right-hand slot, e.g. a pill or a link.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return WorkoutEndsRow(start: WorkoutCaption(caption), end: trailing);
  }
}

/// A small muted value on a card head's right, e.g. `Min 59`.
class WorkoutHeadValue extends StatelessWidget {
  const WorkoutHeadValue(this.text, {super.key, this.strong = false});

  final String text;

  /// Draws the finding of a card in bold ink instead of a muted detail.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Text(
      text,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsXs,
        fontWeight: strong ? TdWeight.fwBold : TdWeight.fwRegular,
        color: strong ? colors.ink : colors.mut,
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
    return TdTap(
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
    return TdTap(
      label: WorkoutSummaryCopy.aboutLoad,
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

/// The stat tiles side by side, in fewer columns when a text needs the room.
class WorkoutStatRow extends StatelessWidget {
  const WorkoutStatRow({super.key, required this.stats});

  final List<WorkoutStat> stats;

  static const double _inset = TdSize.sp10 * 2;

  int _columns(BuildContext context) {
    var widest = 0.0;
    for (final stat in stats) {
      widest = math.max(
        widest,
        math.max(
          textWidth(context, stat.label, WorkoutStatTile.labelStyle),
          textWidth(context, stat.value, WorkoutStatTile.valueStyle),
        ),
      );
    }
    return workoutTileColumns(
      context,
      widest: widest,
      inset: _inset,
      most: stats.length,
    );
  }

  @override
  Widget build(BuildContext context) {
    final columns = _columns(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        for (var first = 0; first < stats.length; first += columns)
          Row(
            spacing: TdSize.sp8,
            children: [
              for (final stat in stats.skip(first).take(columns))
                Expanded(child: WorkoutStatTile(stat: stat)),
            ],
          ),
      ],
    );
  }
}

/// One stat tile: the well fill, the 10 px caption, the value and its unit.
class WorkoutStatTile extends StatelessWidget {
  const WorkoutStatTile({super.key, required this.stat});

  final WorkoutStat stat;

  static const TextStyle labelStyle = TextStyle(
    fontFamily: TdFont.fontSans,
    fontSize: TdSize.fsXs,
    fontWeight: TdWeight.fwMedium,
    height: 13 / TdSize.fsXs,
  );
  static const TextStyle valueStyle = TextStyle(
    fontFamily: TdFont.fontSans,
    fontSize: TdSize.fsValue,
    fontWeight: TdWeight.fwBold,
    height: 24 / TdSize.fsValue,
    leadingDistribution: TextLeadingDistribution.even,
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return MergeSemantics(
      child: Container(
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
            Text(stat.label, style: labelStyle.copyWith(color: colors.mut)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                stat.value,
                maxLines: 1,
                softWrap: false,
                style: valueStyle.copyWith(
                  color: stat.missing ? colors.dim : colors.ink,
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
      maxLines: tdLargeText(context) ? null : 1,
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
