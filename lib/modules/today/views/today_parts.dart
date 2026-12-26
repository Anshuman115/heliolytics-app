// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/utils/sport_display.dart';
import 'package:heliolytics/core/utils/stress_zones.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/dot_grid.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/text_width.dart';
import 'package:heliolytics/core/widgets/stress_zone_parts.dart';
import 'package:heliolytics/core/widgets/zone_color.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/modules/today/views/today_copy.dart';

/// Redraws a Today card when a controller value its [builder] reads changes.
///
/// A card's build runs outside the page's own Obx, so a value the page does
/// not read itself (the dot history, the body status, a past day's late
/// reads) would otherwise never redraw the card. Every card draws the
/// selected day, so the day is always among the values read; that keeps the
/// Obx valid in a branch that reads nothing else.
class TodayObx extends StatelessWidget {
  const TodayObx({super.key, required this.controller, required this.builder});

  final TodayController controller;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) => Obx(() {
    controller.selectedDayKey.value;
    return builder(context);
  });
}

/// A sans line at one of OpenPencil's sizes.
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

/// OpenPencil's big number: the display size, bold, with the tight tracking and the
/// 0.9 line height the frames draw.
Widget todayHeroNumber(String text, {double size = TdSize.fsDisplaySm}) {
  return Builder(
    builder: (context) => Text(
      text,
      style: todaySans(
        size: size,
        weight: TdWeight.fwBold,
        color: context.td.ink,
        letterSpacing: -2.4,
        height: 0.9,
      ),
    ),
  );
}

/// A card surface of the page: the card fill, the card radius and its
/// padding.
class TodayCard extends StatelessWidget {
  /// The roomier supporting-card gap between the title row and the content.
  static const double supportingGap = TdSize.sp9;

  /// Supporting-card vertical padding for the 14 px-side cards.
  static const double supportingVertical = TdSize.sp14;

  const TodayCard({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.symmetric(
      vertical: TdSize.sp10,
      horizontal: TdSize.sp14,
    ),
    this.gap = TdSize.sp5,
    this.height,
    this.minHeight,
    this.spaceBetween = false,
    this.stretch = true,
    this.radius = TdSize.rCard,
  });

  final List<Widget> children;
  final EdgeInsets padding;
  final double gap;
  final double? height;

  /// A floor instead of a fixed height: the card grows with larger text.
  final double? minHeight;
  final bool spaceBetween;

  /// Fills the card's width; false lets each child keep its own width.
  final bool stretch;

  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      constraints: minHeight == null
          ? null
          : BoxConstraints(minHeight: minHeight!),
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
  const TodayCaption(
    this.text, {
    super.key,
    this.color,
    this.size = TdSize.fsXs,
    this.height,
  });

  final String text;

  /// Overrides the muted ink, e.g. the accent SLEEP DEBT caption.
  final Color? color;

  /// Overrides the 10 px size, e.g. the 11 px EVENING caption.
  final double size;

  /// Overrides the font's own line height, e.g. the Evening edges' 14 px box.
  final double? height;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: todaySans(
      size: size,
      weight: TdWeight.fwMedium,
      letterSpacing: TdSize.lsCaps,
      color: color ?? context.td.mut,
      height: height,
    ),
  );
}

/// One line of a card with its parts at the two ends, at least [minHeight]
/// tall. A part that no longer fits, as at a larger text size, moves under the
/// one before it.
class TodayHead extends StatelessWidget {
  const TodayHead({super.key, required this.minHeight, required this.children});

  final double minHeight;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(minHeight: minHeight),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      runAlignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: TdSize.sp8,
      runSpacing: TdSize.sp2,
      children: children,
    ),
  );
}

/// What one tile of [TodaySignalTiles] draws.
typedef TodaySignalTile = ({String label, String? value, SignalTone tone});

/// A row of equal metric tiles, over more rows when a label or a value does
/// not fit its tile.
class TodaySignalTiles extends StatelessWidget {
  const TodaySignalTiles({
    super.key,
    required this.tiles,
    this.roomy = false,
    this.faded = false,
  });

  final List<TodaySignalTile> tiles;
  final bool roomy;
  final bool faded;

  static const double _gap = TdSize.sp6;

  @override
  Widget build(BuildContext context) {
    // The compact tile keeps one 16 px line for its value, so enlarged text
    // takes the regular one, which grows.
    final large = tdLargeText(context);
    final size = large ? SignalSize.regular : SignalSize.compact;
    final label = todaySans(
      size: large ? TdSize.fsCaption : TdSize.fsTiny,
      color: context.td.mut,
    );
    final value = todaySans(
      size: large ? TdSize.fsValue : TdSize.fsBodyLg,
      weight: TdWeight.fwBold,
      color: context.td.ink,
    );
    final padding = large ? TdSize.sp10 + TdSize.sp1 : TdSize.sp8 + TdSize.sp7;
    var widest = 0.0;
    for (final tile in tiles) {
      widest = [
        widest,
        textWidth(context, tile.label, label),
        textWidth(context, tile.value ?? TodayCopy.dash, value),
      ].reduce(math.max);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        bool fits(int columns) =>
            widest + padding <=
            (constraints.maxWidth - _gap * (columns - 1)) / columns;
        final columns = [
          tiles.length,
          if (tiles.length > 3) 3,
          if (tiles.length > 2) 2,
        ].firstWhere(fits, orElse: () => 1);
        return Column(
          mainAxisSize: MainAxisSize.min,
          spacing: _gap,
          children: [
            for (var start = 0; start < tiles.length; start += columns)
              Row(
                spacing: _gap,
                children: [
                  for (var index = start; index < start + columns; index++)
                    Expanded(
                      child: index >= tiles.length
                          ? const SizedBox.shrink()
                          : MergeSemantics(
                              child: TdSignal(
                                size: size,
                                roomy: roomy,
                                label: tiles[index].label,
                                value: tiles[index].value,
                                tone: tiles[index].tone,
                                faded: faded,
                                outlineColor: context.td.dl,
                              ),
                            ),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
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
    return TdTap(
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

/// The day grid with no data at all: 30 empty slots, 10 per row.
class TodayEmptyDots extends StatelessWidget {
  const TodayEmptyDots({super.key});

  @override
  Widget build(BuildContext context) =>
      DotGrid(dot: (_) => const TdDot(kind: DotKind.empty));
}

/// The stage blocks of a night, in OpenPencil's light, rem, deep, awake order.
/// A stage the night did not have draws nothing.
class TodayStageStrip extends StatelessWidget {
  const TodayStageStrip({super.key, required this.session, this.small = false});

  final SleepSession session;

  /// Draws the 12 px variant the sleep debt card uses.
  final bool small;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final stages = [
      (session.lightMins, td.dl, small ? TdSize.sp4 : TdSize.sp6),
      (session.remMins, td.df, small ? TdSize.sp7 : TdSize.sp10),
      (session.deepMins, td.dg, small ? TdSize.sp12 : TdSize.sp16),
      (session.wakeMins, td.ac, small ? TdSize.sp12 : TdSize.sp16),
    ];
    return SizedBox(
      height: small ? TdSize.sp12 : TdSize.sp16,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: TdSize.sp2,
        children: [
          for (final (mins, color, height) in stages)
            if (mins > 0)
              Expanded(
                flex: mins,
                child: Container(
                  height: height,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(TdSize.rHair),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

/// One activity row: sport, start and distance, then its length.
class TodayActivityRow extends StatelessWidget {
  const TodayActivityRow({super.key, required this.activity, this.onTap});

  final ActivityMetric activity;

  /// Opens the day's activity page; null keeps the row still.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final family = activitySportFamily(
      sportType: activity.sportType,
      sportId: activity.sportId,
    );
    final distance = family == SportFamily.distance
        ? activity.distanceM
        : null;
    final lines = tdLargeText(context) ? 2 : 1;
    final row = ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: onTap == null ? TdSize.sp24 + TdSize.sp1 : TdTap.minSize,
      ),
      child: Row(
        spacing: TdSize.sp8,
        children: [
          Icon(
            sportIconFor(
              title: activity.title,
              sportId: activity.sportId,
              sportType: activity.sportType,
            ),
            size: TdSize.sp14,
            color: td.acx,
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activity.title,
                  maxLines: lines,
                  overflow: TextOverflow.ellipsis,
                  style: todaySans(
                    size: TdSize.fsSm,
                    weight: TdWeight.fwSemibold,
                    color: td.ink,
                    height: 1.05,
                  ),
                ),
                Text(
                  '${formatChartTime(activity.startedAt)}'
                  '${distance == null ? '' : '${TodayCopy.separator}${TodayCopy.distance(distance)}'}',
                  maxLines: lines,
                  overflow: TextOverflow.ellipsis,
                  style: todaySans(
                    size: TdSize.fsTiny,
                    color: td.mut,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
          Text(
            TodayCopy.minutes(activity.durationSec),
            style: todaySans(size: TdSize.fsXs, color: td.mut),
          ),
        ],
      ),
    );
    final tap = onTap;
    if (tap == null) return row;
    return TdTap(
      onTap: tap,
      child: row,
    );
  }
}

/// The day without a workout: what the strap is doing about it and the entry
/// to add one by hand.
class TodayEmptyActivities extends StatelessWidget {
  const TodayEmptyActivities({super.key, this.autoDetect, this.onAdd});

  /// The strap's workout detection as last set; null when it is not known.
  final bool? autoDetect;

  /// Adds an activity; null draws no Add chip.
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: TdSize.sp40 + TdSize.sp10),
      child: Row(
        spacing: TdSize.sp8,
        children: [
          Icon(TdIcons.footprints, size: TdSize.sp16, color: td.dim),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp2,
              children: [
                Text(
                  TodayCopy.noActivities,
                  style: todaySans(
                    size: TdSize.fsLabel,
                    weight: TdWeight.fwSemibold,
                    color: td.ink,
                  ),
                ),
                if (autoDetect case final on?)
                  Text(
                    TodayCopy.autoDetect(on),
                    style: todaySans(size: TdSize.fsXs, color: td.mut),
                  ),
              ],
            ),
          ),
          if (onAdd != null)
            TodayInkChip(label: TodayCopy.add, onTap: onAdd),
        ],
      ),
    );
  }
}

/// One bar of a stress strip in its zone's colour and outline. The latest
/// reading's bar carries a dot, so its zone stays readable.
class TodayStressBarMark extends StatelessWidget {
  const TodayStressBarMark({
    super.key,
    required this.height,
    required this.zone,
    this.latest = false,
  });

  final double height;
  final StressZone? zone;
  final bool latest;

  static const double _dot = TdSize.sp4;

  /// The room a strip keeps over its tallest bar for the dot.
  static const double dotRoom = _dot + TdSize.sp2;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final outline = zone == null || height <= 0
        ? null
        : stressZoneOutline(td, zone!);
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: TdSize.sp2,
      children: [
        if (latest)
          Container(
            width: _dot,
            height: _dot,
            decoration: BoxDecoration(color: td.acx, shape: BoxShape.circle),
          ),
        Container(
          width: double.infinity,
          height: height,
          decoration: BoxDecoration(
            color: zone == null ? td.dl : stressZoneColor(td, zone!.index),
            borderRadius: BorderRadius.circular(TdSize.rHair),
            border: outline == null ? null : Border.all(color: outline),
          ),
        ),
      ],
    );
  }
}

/// The page with every card but Recovery hidden: the empty card and the way
/// to show the cards again.
class TodayAllHiddenCard extends StatelessWidget {
  const TodayAllHiddenCard({super.key, required this.onShowCards});

  final VoidCallback onShowCards;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdDashed(
      color: td.line,
      child: SizedBox(
        height: TdSize.sp64 * 3 + TdSize.sp15,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: TdSize.sp22,
            horizontal: TdSize.sp20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: TdSize.sp40 + TdSize.sp4,
                height: TdSize.sp40 + TdSize.sp4,
                decoration: BoxDecoration(
                  color: td.ac,
                  borderRadius: BorderRadius.circular(TdSize.rTile),
                ),
                child: Icon(TdIcons.eyeOff, size: 22, color: td.onac),
              ),
              const SizedBox(height: TdSize.sp10),
              Text(
                TodayCopy.allHidden,
                style: todaySans(
                  size: TdSize.fsValue,
                  weight: TdWeight.fwBold,
                  color: td.ink,
                ),
              ),
              const SizedBox(height: TdSize.sp10),
              Text(
                TodayCopy.onlyRecoveryShows,
                style: todaySans(size: TdSize.fsLabel, color: td.mut),
              ),
              const SizedBox(height: TdSize.sp10),
              TdTap(
                onTap: onShowCards,
                child: Container(
                  height: TdSize.sp40 + TdSize.sp8,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: td.well,
                    borderRadius: BorderRadius.circular(TdSize.rButton),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: TdSize.sp8,
                    children: [
                      Icon(TdIcons.eye, size: 18, color: td.ink),
                      Text(
                        TodayCopy.showCards,
                        style: todaySans(
                          size: TdSize.fsTitleSm,
                          weight: TdWeight.fwBold,
                          color: td.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
