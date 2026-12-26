// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';

/// The loading state: OpenPencil's grey blocks where the hero, the day chart and the
/// three cards will be.
class StressLoading extends StatelessWidget {
  const StressLoading({super.key});

  /// The OpenPencil's 28 skeleton bar heights.
  static const List<double> _bars = [
    18,
    55,
    40,
    25,
    62,
    47,
    32,
    69,
    54,
    39,
    24,
    61,
    46,
    31,
    68,
    53,
    38,
    23,
    60,
    45,
    30,
    67,
    52,
    37,
    22,
    59,
    44,
    29,
  ];

  static const double _barWidth = 6;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    Widget pill(double height, {double radius = TdSize.rPill}) => Container(
      height: height,
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
    Widget card({
      required double height,
      required List<Widget> children,
      double spacing = TdSize.sp8,
    }) => TdCard(
      height: height,
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: spacing,
        children: children,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        card(
          height: 102,
          spacing: TdSize.sp10,
          children: [pill(TdSize.sp10), pill(54)],
        ),
        card(
          height: 128,
          children: [
            pill(TdSize.sp12),
            SizedBox(
              height: 80,
              child: Row(
                spacing: TdSize.sp4,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final height in _bars)
                    Flexible(
                      child: Container(
                        width: _barWidth,
                        height: height,
                        decoration: BoxDecoration(
                          color: colors.well,
                          borderRadius: BorderRadius.circular(TdSize.rBarLg),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        card(
          height: 74,
          children: [pill(TdSize.sp10), pill(TdSize.sp10), pill(TdSize.sp10)],
        ),
        card(
          height: 74,
          children: [pill(TdSize.sp10), pill(TdSize.sp10), pill(TdSize.sp10)],
        ),
        card(height: 60, children: [_DotRow(), _DotRow()]),
      ],
    );
  }
}

class _DotRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
      spacing: TdSize.sp12,
      children: [
        for (var index = 0; index < 12; index++)
          Flexible(
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: colors.well,
                shape: BoxShape.circle,
              ),
            ),
          ),
      ],
    );
  }
}
