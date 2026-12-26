// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/modules/night/views/night_style.dart';

/// The load in progress: OpenPencil's grey blocks where the hero, the timeline, the
/// stages, the sleep stress and the tiles will be.
class NightLoading extends StatelessWidget {
  const NightLoading({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    Widget bar(double height, {double radius = TdSize.rSm}) => SizedBox(
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.dl,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
    return TdLoading(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          NightCard(
            gap: TdSize.sp14,
            children: [
              SizedBox(
                height: 58,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 112,
                    height: 58,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.dl,
                        borderRadius: BorderRadius.circular(TdSize.rTile),
                      ),
                    ),
                  ),
                ),
              ),
              bar(12),
            ],
          ),
          NightCard(
            gap: TdSize.sp10,
            children: [
              bar(12),
              SizedBox(
                height: 96,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.well,
                    borderRadius: BorderRadius.circular(TdSize.rLg),
                  ),
                ),
              ),
            ],
          ),
          NightCard(
            gap: TdSize.sp12,
            children: [bar(12), bar(12), bar(12), bar(12)],
          ),
          NightCard(
            gap: TdSize.sp12,
            children: [
              bar(12),
              bar(10, radius: TdSize.rPill),
            ],
          ),
          NightCard(gap: TdSize.sp10, children: [bar(12)]),
        ],
      ),
    );
  }
}
