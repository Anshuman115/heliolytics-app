// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/td_motion.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/data/models/sleep_day.dart';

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

/// How much the phone enlarges the page's small text.
double nightTextScale(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(TdSize.fsLabel) / TdSize.fsLabel;

/// The width inside the page's gutters.
double nightPageWidth(BuildContext context) =>
    MediaQuery.sizeOf(context).width - TdScreen.screenPadding.horizontal;

/// The width inside a [NightCard] with its own padding.
double nightCardWidth(BuildContext context) =>
    nightPageWidth(context) - NightCard.edge.horizontal;

/// The room the stage names take beside the timeline and the stage tracks.
double nightLaneGutter(BuildContext context) =>
    52 * nightTextScale(context) + TdSize.sp10;

/// The fill of a stage bar. The light stage is close to the card, so it also
/// wears an edge.
BoxDecoration nightStageFill(
  TdColors colors,
  SleepStageKind kind, {
  required double radius,
}) => BoxDecoration(
  color: switch (kind) {
    SleepStageKind.awake => colors.ac,
    SleepStageKind.rem => colors.df,
    SleepStageKind.light || SleepStageKind.unknown => colors.dl,
    SleepStageKind.deep => colors.dg,
  },
  border: kind == SleepStageKind.light ? Border.all(color: colors.df) : null,
  borderRadius: BorderRadius.circular(radius),
);

/// A figure whose read is still out: a still bar in the figure's place, which
/// fades to [child] once it lands.
class NightPending extends StatelessWidget {
  const NightPending({
    super.key,
    required this.pending,
    required this.width,
    required this.height,
    required this.child,
    this.tone = SkeletonTone.dl,
    this.alignment = Alignment.centerLeft,
  });

  final bool pending;
  final double width;
  final double height;
  final SkeletonTone tone;

  /// The edge the bar and [child] share while one fades over the other.
  final Alignment alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scale = nightTextScale(context);
    return AnimatedSwitcher(
      duration: tdMotion(context, const Duration(milliseconds: 150)),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeOut,
      layoutBuilder: (current, previous) =>
          Stack(alignment: alignment, children: [...previous, ?current]),
      // The switcher drops the old child at once when both have the same key.
      child: KeyedSubtree(
        key: ValueKey(pending),
        child: pending
            ? TdSkeleton(
                width: width * scale,
                height: height * scale,
                tone: tone,
              )
            : child,
      ),
    );
  }
}

/// A card surface of the page: the card fill, the card radius and its padding.
class NightCard extends StatelessWidget {
  const NightCard({
    super.key,
    required this.children,
    this.gap = TdSize.sp4,
    this.padding = edge,
  });

  static const EdgeInsets edge = EdgeInsets.symmetric(
    vertical: TdSize.sp18,
    horizontal: TdSize.sp20,
  );

  final List<Widget> children;
  final double gap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return TdCard(
      padding: padding,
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
        crossAxisAlignment: CrossAxisAlignment.stretch,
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
