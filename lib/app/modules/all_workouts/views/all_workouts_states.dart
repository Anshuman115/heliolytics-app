// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_button.dart';
import 'package:heliolytics/app/core/widgets/components/td_card.dart';
import 'package:heliolytics/app/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/app/core/widgets/components/td_skeleton.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/all_workouts/views/all_workouts_copy.dart';

/// The loading frame: the hero, filter and list skeletons.
class AllWorkoutsLoading extends StatelessWidget {
  const AllWorkoutsLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        TdCard(
          padding: const EdgeInsets.symmetric(
            vertical: TdSize.sp14,
            horizontal: TdSize.sp18,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp8,
            children: [
              const TdSkeleton(width: 110, height: 10),
              const TdSkeleton(width: 90, height: 52),
              SizedBox(
                height: 20,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var index = 0; index < 10; index++)
                      const TdSkeleton(
                        width: 20,
                        height: 20,
                        radius: 10,
                        tone: SkeletonTone.dl,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Row(
          spacing: TdSize.sp6,
          children: [
            TdSkeleton(width: 44, height: 32),
            TdSkeleton(width: 52, height: 32),
            TdSkeleton(width: 58, height: 32),
            TdSkeleton(width: 80, height: 32),
            TdSkeleton(width: 56, height: 32),
          ],
        ),
        TdCard(
          padding: const EdgeInsets.symmetric(
            vertical: TdSize.sp12,
            horizontal: TdSize.sp18,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp10,
            children: [
              const TdSkeleton(width: 80, height: 10),
              for (var index = 0; index < 5; index++)
                const Row(
                  spacing: TdSize.sp10,
                  children: [
                    TdSkeleton(width: 38, height: 38, radius: 19),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: TdSize.sp6,
                      children: [
                        TdSkeleton(width: 140, height: 12),
                        TdSkeleton(width: 100, height: 9),
                      ],
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The empty frame: the empty card, its two entries and the hand note.
class AllWorkoutsEmpty extends StatelessWidget {
  const AllWorkoutsEmpty({
    super.key,
    required this.onStart,
    required this.onAdd,
  });

  final VoidCallback onStart;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        TdCard(
          padding: const EdgeInsets.all(TdSize.sp20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp12,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.ac,
                    borderRadius: BorderRadius.circular(TdSize.rTile),
                  ),
                  child: Icon(
                    TdIcons.footprints,
                    size: TdSize.sp22,
                    color: colors.onac,
                  ),
                ),
              ),
              Text(
                AllWorkoutsCopy.emptyTitle,
                style: TextStyle(
                  fontFamily: TdFont.fontHand,
                  fontSize: TdSize.fsHand,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 31 / TdSize.fsHand,
                ),
              ),
              Text(
                AllWorkoutsCopy.emptyBody,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 17 / TdSize.fsLabel,
                ),
              ),
              TdButton(
                label: AllWorkoutsCopy.startWorkout,
                icon: TdIcons.play,
                onPressed: onStart,
              ),
              TdButton(
                label: AllWorkoutsCopy.addOne,
                icon: TdIcons.plus,
                kind: ButtonKind.secondary,
                onPressed: onAdd,
              ),
            ],
          ),
        ),
        const TdHandNote(AllWorkoutsCopy.emptyNote),
      ],
    );
  }
}

/// The error frame: the error card, the ghost card and the hand note.
class AllWorkoutsError extends StatelessWidget {
  const AllWorkoutsError({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        TdCard(
          padding: const EdgeInsets.all(TdSize.sp20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp12,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.ac,
                    borderRadius: BorderRadius.circular(TdSize.rTile),
                  ),
                  child: Icon(
                    TdIcons.cloudOff,
                    size: TdSize.sp22,
                    color: colors.onac,
                  ),
                ),
              ),
              Text(
                AllWorkoutsCopy.errorTitle,
                style: TextStyle(
                  fontFamily: TdFont.fontHand,
                  fontSize: TdSize.fsHand,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 31 / TdSize.fsHand,
                ),
              ),
              Text(
                AllWorkoutsCopy.errorBody,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 17 / TdSize.fsLabel,
                ),
              ),
              TdButton(
                label: AllWorkoutsCopy.tryAgain,
                icon: TdIcons.refreshCw,
                onPressed: onRetry,
              ),
            ],
          ),
        ),
        const TdCard(
          padding: EdgeInsets.symmetric(
            vertical: TdSize.sp16,
            horizontal: TdSize.sp18,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp10,
            children: [
              TdSkeleton(width: 76, height: 10),
              TdSkeleton(width: 210, height: 22),
              TdSkeleton(width: 130, height: 10),
            ],
          ),
        ),
        const TdHandNote(AllWorkoutsCopy.errorNote),
      ],
    );
  }
}
