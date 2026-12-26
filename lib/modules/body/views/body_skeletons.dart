// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';

/// The loading state: the OpenPencil's grey blocks where the hero, the vitals, the
/// chart and the baseline card will be.
class BodySkeletons extends StatelessWidget {
  const BodySkeletons({super.key});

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

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    Widget block(double height) => Container(
      height: height,
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rXs),
      ),
    );
    Widget card({
      required double height,
      required List<Widget> children,
      EdgeInsets padding = const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp14,
      ),
      double spacing = TdSize.sp8,
    }) => TdCard(
      height: height,
      padding: padding,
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
          children: [block(TdSize.sp10), block(54)],
        ),
        Column(
          spacing: TdSize.sp8,
          children: [
            for (var row = 0; row < 2; row++)
              Row(
                spacing: TdSize.sp8,
                children: [
                  for (var column = 0; column < 3; column++)
                    Expanded(child: block(74)),
                ],
              ),
          ],
        ),
        card(
          height: 128,
          children: [
            block(TdSize.sp12),
            SizedBox(
              height: 80,
              child: Row(
                spacing: TdSize.sp4,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final height in _bars)
                    Flexible(
                      child: Container(
                        width: TdSize.sp6,
                        height: height,
                        decoration: BoxDecoration(
                          color: colors.well,
                          borderRadius: BorderRadius.circular(TdSize.rXs),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        card(
          height: 52,
          padding: const EdgeInsets.symmetric(
            horizontal: TdSize.sp20,
            vertical: TdSize.sp12,
          ),
          children: [block(TdSize.sp10), block(TdSize.sp10)],
        ),
      ],
    );
  }
}
