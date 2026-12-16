// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_card.dart';
import 'package:heliolytics/app/core/widgets/components/td_skeleton.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_chooser_copy.dart';

/// The usual card while the activities load.
class SportUsualSkeleton extends StatelessWidget {
  const SportUsualSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp16,
        vertical: TdSize.sp14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: TdSize.sp4),
            child: Row(
              children: [
                _Caption(SportChooserCopy.usual),
                Spacer(),
                _Caption(SportChooserCopy.loadingLabel),
              ],
            ),
          ),
          Row(
            spacing: TdSize.sp12,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: colors.well,
                  borderRadius: BorderRadius.circular(TdSize.r17),
                ),
              ),
              const Expanded(
                child: SizedBox(
                  height: 40,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: TdSize.sp8,
                    children: [
                      TdSkeleton(width: 150, height: 22, radius: TdSize.rSm),
                      TdSkeleton(width: 100, height: 10, radius: TdSize.rSm),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const Row(
            spacing: TdSize.sp8,
            children: [
              Expanded(child: TdSkeleton(height: 46, radius: TdSize.rXl)),
              Expanded(child: TdSkeleton(height: 46, radius: TdSize.rXl)),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: TdSize.sp6,
            children: [
              for (var index = 0; index < 10; index++)
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: index < 4 ? colors.df : colors.dl,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The recent strip while the activities load.
class SportRecentSkeleton extends StatelessWidget {
  const SportRecentSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: TdSize.sp4),
          child: _Caption(SportChooserCopy.recent),
        ),
        Row(
          spacing: TdSize.sp8,
          children: [
            TdSkeleton(
              width: 70,
              height: 32,
              radius: TdSize.rXl,
              tone: SkeletonTone.card,
            ),
            TdSkeleton(
              width: 116,
              height: 32,
              radius: TdSize.rXl,
              tone: SkeletonTone.card,
            ),
            TdSkeleton(
              width: 80,
              height: 32,
              radius: TdSize.rXl,
              tone: SkeletonTone.card,
            ),
          ],
        ),
      ],
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Text(
      label,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsCaption,
        fontWeight: TdWeight.fwMedium,
        color: colors.mut,
        height: 14 / TdSize.fsCaption,
      ),
    );
  }
}
