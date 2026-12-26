// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/modules/workouts/views/ready_copy.dart';
import 'package:heliolytics/modules/workouts/views/workout_ends_row.dart';
import 'package:heliolytics/modules/workouts/views/workout_tiles.dart';

/// The LAST TIME caption with its date, and the figures in rows of three.
class ReadyLastTime extends StatelessWidget {
  const ReadyLastTime({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final startedAt = controller.lastStartedAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: TdSize.sp4),
          child: WorkoutEndsRow(
            start: Text(
              ReadyCopy.lastTime,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwMedium,
                color: colors.mut,
                letterSpacing: TdSize.lsCaps,
                height: 14 / TdSize.fsCaption,
              ),
            ),
            end: startedAt == null
                ? null
                : Text(
                    ReadyCopy.dateLabel(startedAt),
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsCaption,
                      fontWeight: TdWeight.fwMedium,
                      color: colors.mut,
                      height: 14 / TdSize.fsCaption,
                    ),
                  ),
          ),
        ),
        WorkoutTiles([
          for (final figure in controller.lastTimeFigures)
            (
              label: ReadyCopy.figureLabel(figure),
              value: ReadyCopy.figureValue(figure, controller),
            ),
        ]),
      ],
    );
  }
}
