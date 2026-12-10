// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_chooser_copy.dart';

/// The usual card while the activities load.
class SportUsualSkeleton extends StatelessWidget {
  const SportUsualSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp16,
        vertical: TdSize.sp14,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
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
                      _Bar(width: 150, height: 22, radius: TdSize.rSm),
                      _Bar(width: 100, height: 10, radius: TdSize.rSm),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const Row(
            spacing: TdSize.sp8,
            children: [
              Expanded(child: _Mini()),
              Expanded(child: _Mini()),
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
            _ChipSkeleton(width: 70),
            _ChipSkeleton(width: 116),
            _ChipSkeleton(width: 80),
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

class _Bar extends StatelessWidget {
  const _Bar({required this.width, required this.height, required this.radius});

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

class _Mini extends StatelessWidget {
  const _Mini();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: context.td.well,
        borderRadius: BorderRadius.circular(TdSize.rXl),
      ),
    );
  }
}

class _ChipSkeleton extends StatelessWidget {
  const _ChipSkeleton({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 32,
      decoration: BoxDecoration(
        color: context.td.card,
        borderRadius: BorderRadius.circular(TdSize.rXl),
      ),
    );
  }
}
