// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/modules/sleep_score/views/sleep_score_copy.dart';
import 'package:heliolytics/modules/sleep_score/views/sleep_score_style.dart';

/// The read in flight: the hero and factor skeletons and the empty month grid.
class SleepScoreLoading extends StatelessWidget {
  const SleepScoreLoading({super.key});

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdLoading(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(TdSize.sp4, TdSize.sp6, TdSize.sp4, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp10,
              children: [
                TdSkeleton(width: 150, height: 84, radius: TdSize.rCard),
                TdSkeleton(width: 120, height: 12, radius: TdSize.rSm),
              ],
            ),
          ),
          TdCard(
            padding: const EdgeInsets.symmetric(
              vertical: TdSize.sp18,
              horizontal: TdSize.sp20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp14,
              children: [
                Text(
                  SleepScoreCopy.readingTheNight,
                  style: scoreCaption(context),
                ),
                // The frame already says it is loading.
                ExcludeSemantics(
                  child: TdPill(
                    label: SleepScoreCopy.loading,
                    tone: PillTone.well,
                    labelColor: td.mut,
                  ),
                ),
                for (var index = 0; index < 2; index++)
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: TdSize.sp8,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TdSkeleton(
                            width: 110,
                            height: 14,
                            radius: TdSize.rPill,
                          ),
                          TdSkeleton(
                            width: 70,
                            height: 22,
                            radius: TdSize.rPill,
                          ),
                        ],
                      ),
                      TdSkeleton(
                        width: double.infinity,
                        height: 10,
                        radius: TdSize.rPill,
                      ),
                    ],
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: TdSize.sp10),
            child: Column(
              spacing: TdSize.sp8,
              children: [
                for (var row = 0; row < 3; row++)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: TdSize.sp8,
                    children: [
                      for (var column = 0; column < 10; column++)
                        const TdDot(kind: DotKind.empty),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
