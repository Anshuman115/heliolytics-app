// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/modules/today/views/today_copy.dart';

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

/// The stage blocks of a night, in OpenPencil's light, rem, deep, awake order.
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
            Expanded(
              flex: mins <= 0 ? 1 : mins,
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
    final distance = activity.distanceM;
    final row = SizedBox(
      height: TdSize.sp24 + TdSize.sp1,
      child: Row(
        spacing: TdSize.sp8,
        children: [
          Icon(_icon(activity.sportName), size: TdSize.sp14, color: td.acx),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activity.sportName,
                  maxLines: 1,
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
                  maxLines: 1,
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
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: tap,
      child: row,
    );
  }

  /// OpenPencil draws footprints for runs and walks and a bike for rides.
  static IconData _icon(String sportName) {
    final name = sportName.toLowerCase();
    const rides = ['ride', 'bike', 'cycl', 'spin'];
    if (rides.any(name.contains)) return TdIcons.bike;
    return TdIcons.footprints;
  }
}

/// The day without a workout: what the strap is doing about it and the entry
/// to add one by hand.
class TodayEmptyActivities extends StatelessWidget {
  const TodayEmptyActivities({super.key, this.onAdd});

  /// The shell's way into the activity tab; null keeps the chip inert.
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: TdSize.sp40 + TdSize.sp10,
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
                Text(
                  TodayCopy.autoDetectOn,
                  style: todaySans(size: TdSize.fsXs, color: td.mut),
                ),
              ],
            ),
          ),
          TodayInkChip(label: TodayCopy.add, onTap: onAdd),
        ],
      ),
    );
  }
}

/// The bar colour for an hourly stress value, shared by both stress cards.
Color todayZoneBarColor(TdColors td, StressZone? zone) => switch (zone) {
  StressZone.high => td.ac,
  StressZone.medium => td.df,
  StressZone.low => td.dl,
  null => td.dl,
};

/// The page with every card but Recovery hidden: the empty card and the way
/// to show the cards again.
class TodayAllHiddenCard extends StatelessWidget {
  const TodayAllHiddenCard({super.key, required this.onShowCards});

  final VoidCallback onShowCards;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return CustomPaint(
      painter: _DashedCardPainter(color: td.line),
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
              GestureDetector(
                behavior: HitTestBehavior.opaque,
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

/// The dashed edge of a card with no fill.
class _DashedCardPainter extends CustomPainter {
  const _DashedCardPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(TdSize.rCard),
        ),
      );
    const dash = 5.0;
    const gap = 4.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + dash), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedCardPainter oldDelegate) =>
      oldDelegate.color != color;
}
