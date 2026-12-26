// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_skeleton.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/modules/today/views/today_body_card.dart';
import 'package:heliolytics/modules/today/views/today_hero.dart';
import 'package:heliolytics/modules/today/views/today_parts.dart';

/// The loading frame: the hero keeps its caption, legend and hand note while
/// the value, dots and the four lower cards show their grey skeletons.
class TodayLoading extends StatelessWidget {
  const TodayLoading({super.key, required this.controller});

  final TodayController controller;

  static const double _pairHeight = TdSize.sp64 + TdSize.sp40 + TdSize.sp6;

  @override
  Widget build(BuildContext context) {
    return TdLoading(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          TodayHero(controller: controller, mode: TodayHeroMode.loading),
          Row(
            spacing: TdSize.sp8,
            children: [
              for (var i = 0; i < 2; i++)
                const Expanded(child: _PairSkeleton(height: _pairHeight)),
            ],
          ),
          const TodayBodySkeleton(),
          const _StripSkeleton(),
          const _DaySkeleton(),
        ],
      ),
    );
  }
}

class _PairSkeleton extends StatelessWidget {
  const _PairSkeleton({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return TodayCard(
      height: height,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp11,
        horizontal: TdSize.sp12,
      ),
      gap: TdSize.sp8,
      stretch: false,
      children: const [
        TdSkeleton(
          width: TdSize.sp40 + TdSize.sp14,
          height: TdSize.sp9,
          radius: TdSize.rPill,
          tone: SkeletonTone.dl,
        ),
        TdSkeleton(
          width: TdSize.sp64 + TdSize.sp20,
          height: TdSize.sp20,
          radius: TdSize.rMd,
          tone: SkeletonTone.dl,
        ),
        TdSkeleton(
          width: TdSize.sp64 + TdSize.sp40 + TdSize.sp6,
          height: TdSize.sp8,
          radius: TdSize.rXs,
          tone: SkeletonTone.dl,
        ),
      ],
    );
  }
}

class _StripSkeleton extends StatelessWidget {
  const _StripSkeleton();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp14,
      ),
      gap: TdSize.sp8,
      stretch: false,
      children: [
        const TdSkeleton(
          width: TdSize.sp40 + TdSize.sp18,
          height: TdSize.sp9,
          radius: TdSize.rPill,
          tone: SkeletonTone.dl,
        ),
        SizedBox(
          height: TdSize.sp20,
          child: Row(
            spacing: TdSize.sp4,
            children: [
              for (var i = 0; i < 14; i++)
                Expanded(
                  child: Container(
                    height: TdSize.sp20,
                    decoration: BoxDecoration(
                      color: td.well,
                      borderRadius: BorderRadius.circular(TdSize.rHair),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DaySkeleton extends StatelessWidget {
  const _DaySkeleton();

  @override
  Widget build(BuildContext context) {
    return const TodayCard(
      padding: EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp14,
      ),
      gap: TdSize.sp7,
      stretch: false,
      children: [
        TdSkeleton(
          width: TdSize.sp40 + TdSize.sp2,
          height: TdSize.sp9,
          radius: TdSize.rPill,
          tone: SkeletonTone.dl,
        ),
        TdSkeleton(
          width: TdSize.sp64 * 2 + TdSize.sp64 + TdSize.sp40 + TdSize.sp4,
          height: TdSize.sp10,
          radius: TdSize.rPill,
          tone: SkeletonTone.dl,
        ),
        TdSkeleton(
          width: TdSize.sp64 * 2 + TdSize.sp40 + TdSize.sp20,
          height: TdSize.sp10,
          radius: TdSize.rPill,
          tone: SkeletonTone.dl,
        ),
      ],
    );
  }
}
