// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/modules/sleep_score/views/sleep_score_copy.dart';
import 'package:heliolytics/app/modules/sleep_score/views/sleep_score_style.dart';

/// The read in flight: the hero and factor skeletons and the empty month grid.
class SleepScoreLoading extends StatelessWidget {
  const SleepScoreLoading({super.key});

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(TdSize.sp4, TdSize.sp6, TdSize.sp4, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp10,
            children: [
              _Block(width: 150, height: 84, radius: TdSize.rCard),
              _Block(width: 120, height: 12, radius: TdSize.rSm),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(
            vertical: TdSize.sp18,
            horizontal: TdSize.sp20,
          ),
          decoration: BoxDecoration(
            color: td.card,
            borderRadius: BorderRadius.circular(TdSize.rCard),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp14,
            children: [
              Text(
                SleepScoreCopy.readingTheNight,
                style: scoreCaption(context),
              ),
              TdPill(
                label: SleepScoreCopy.loading,
                tone: PillTone.well,
                labelColor: td.mut,
              ),
              for (var index = 0; index < 2; index++)
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: TdSize.sp8,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _Block(width: 110, height: 14),
                        _Block(width: 70, height: 22),
                      ],
                    ),
                    _Block(width: double.infinity, height: 10),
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
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({
    required this.width,
    required this.height,
    this.radius = TdSize.rPill,
  });

  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.td.well,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}
