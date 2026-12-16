// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/day/views/day_hero_card.dart';

/// The loading state: the hero skeleton and four card skeletons.
class DayLoadingContent extends StatelessWidget {
  const DayLoadingContent({super.key});

  static const int _dotCount = 10;
  static const int _dotRows = 3;

  // OpenPencil draws the skeleton bars at hand-picked widths; the values are token
  // sums because no single token matches them.
  static const double _heroBarWidth = TdSize.sp64 * 2 + TdSize.sp32;
  static const double _heroBarHeight = TdSize.sp40 + TdSize.sp18;
  static const double _shortBar = TdSize.sp64 + TdSize.sp20;
  static const double _mediumBar = TdSize.sp64 * 3 + TdSize.sp18;
  static const double _longBar = TdSize.sp64 * 3 + TdSize.sp40 + TdSize.sp18;
  static const double _halfBar = TdSize.sp64 * 2 + TdSize.sp12;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: TdSize.sp20,
            vertical: TdSize.sp14,
          ),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(TdSize.rCard),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp10,
            children: [
              const DayHeroCaption(),
              const Align(
                alignment: Alignment.centerLeft,
                child: _SkeletonBar(
                  width: _heroBarWidth,
                  height: _heroBarHeight,
                ),
              ),
              Column(
                spacing: TdSize.sp8,
                children: [
                  for (var row = 0; row < _dotRows; row++)
                    Row(
                      spacing: TdSize.sp8,
                      children: [
                        for (var dot = 0; dot < _dotCount; dot++)
                          Container(
                            width: TdSize.sp20,
                            height: TdSize.sp20,
                            decoration: BoxDecoration(
                              color: colors.dl,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
        for (var card = 0; card < 4; card++)
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: TdSize.sp18,
              vertical: TdSize.sp16,
            ),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(TdSize.rCard),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp10,
              children: [
                const _SkeletonBar(width: _shortBar, height: TdSize.sp10),
                _SkeletonBar(
                  width: card == 0 ? _mediumBar : _longBar,
                  height: TdSize.sp12,
                ),
                const _SkeletonBar(width: _halfBar, height: TdSize.sp12),
              ],
            ),
          ),
      ],
    );
  }
}

class _SkeletonBar extends StatelessWidget {
  const _SkeletonBar({required this.width, required this.height});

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
