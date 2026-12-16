// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';

/// The shared frame of the two week charts: the head with its caption and
/// scale or legend, the seven bars, the weekday letters, the aim track and
/// the footer pair. The bars themselves stay with their row.
class WeekTotalCard extends StatelessWidget {
  const WeekTotalCard({
    super.key,
    required this.barColumns,
    required this.days,
    required this.fill,
    required this.footerLeft,
    this.headTrailing,
    this.footerRight,
    this.onTap,
  });

  /// The seven bars, oldest first, each already sized and coloured.
  final List<Widget> barColumns;

  /// The weekday letter and selected state under each bar.
  final List<({String letter, bool selected})> days;

  /// How much of the aim track is filled, from 0 to 1.
  final double fill;

  final String footerLeft;
  final String? footerRight;

  /// The widget on the right of the head: the aim label or the bar legend.
  final Widget? headTrailing;

  final VoidCallback? onTap;

  /// The height of the bar strip OpenPencil draws.
  static const double barArea = 90;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp14,
          horizontal: TdSize.sp20,
        ),
        decoration: BoxDecoration(
          color: td.card,
          borderRadius: BorderRadius.circular(TdSize.rCard),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            SizedBox(
              height: TdSize.sp15,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    HealthMetricsCopy.byDay,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsCaption,
                      fontWeight: TdWeight.fwMedium,
                      color: td.mut,
                      letterSpacing: 1,
                    ),
                  ),
                  if (headTrailing != null) headTrailing!,
                ],
              ),
            ),
            SizedBox(
              height: barArea,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: TdSize.sp10,
                children: [for (final bar in barColumns) Expanded(child: bar)],
              ),
            ),
            SizedBox(
              height: TdSize.sp13,
              child: Row(
                spacing: TdSize.sp10,
                children: [
                  for (final day in days)
                    Expanded(
                      child: Center(
                        child: Text(
                          day.letter,
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsXs,
                            fontWeight: TdWeight.fwSemibold,
                            color: day.selected ? td.ink : td.mut,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            _progress(context),
            SizedBox(
              height: TdSize.sp15,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    footerLeft,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsSm,
                      fontWeight: TdWeight.fwBold,
                      color: td.ink,
                    ),
                  ),
                  if (footerRight != null)
                    Text(
                      footerRight!,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsSm,
                        fontWeight: TdWeight.fwRegular,
                        color: td.mut,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _progress(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: TdSize.sp22,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          Container(
            width: double.infinity,
            height: TdSize.sp8,
            decoration: BoxDecoration(
              color: td.well,
              borderRadius: BorderRadius.circular(TdSize.rXs),
            ),
          ),
          FractionallySizedBox(
            widthFactor: fill.clamp(0.0, 1.0),
            child: Container(
              height: TdSize.sp8,
              decoration: BoxDecoration(
                color: td.ac,
                borderRadius: BorderRadius.circular(TdSize.rXs),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One bar of the week strip, bottom aligned in the [WeekTotalCard.barArea]
/// and rounded on every corner.
class WeekBar extends StatelessWidget {
  const WeekBar({
    super.key,
    required this.height,
    required this.color,
    this.radius = TdSize.rSm,
  });

  final double height;
  final Color color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        width: double.infinity,
        height: height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}

/// The three pixel line OpenPencil draws for a day with no activity.
class WeekEmptyBar extends StatelessWidget {
  const WeekEmptyBar({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        width: double.infinity,
        height: TdSize.sp3,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(TdSize.rBar),
        ),
      ),
    );
  }
}

/// The 10 px dot and word pairs in a chart head, e.g. Moderate and
/// Vigorous ×2.
class WeekLegend extends StatelessWidget {
  const WeekLegend({super.key, required this.keys});

  final List<({String label, Color color})> keys;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: TdSize.sp10,
      children: [
        for (final key in keys)
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: TdSize.sp5,
            children: [
              Container(
                width: TdSize.sp10,
                height: TdSize.sp10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: key.color,
                ),
              ),
              Text(
                key.label,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsSm,
                  fontWeight: TdWeight.fwRegular,
                  color: td.mut,
                ),
              ),
            ],
          ),
      ],
    );
  }
}
