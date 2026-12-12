// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_round_control.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/workouts/controllers/live_distance_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/live_distance_copy.dart';

/// The bottom row: lap, pause or resume, and the hold-to-end button.
class LiveDistanceControls extends StatelessWidget {
  const LiveDistanceControls({super.key, required this.controller});

  final LiveDistanceController controller;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final paused =
        state == LiveDistanceState.paused ||
        state == LiveDistanceState.autoPaused;
    return SizedBox(
      height: 96,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: TdSize.sp6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (paused)
              const SizedBox(width: 92, height: 60)
            else
              TdRoundControl(
                size: 60,
                fill: RoundControlFill.card,
                icon: TdIcons.flag,
                iconSize: 22,
                label: LiveDistanceCopy.lapLabel,
                onTap: controller.lap,
              ),
            TdRoundControl(
              size: 76,
              fill: RoundControlFill.accent,
              icon: paused ? TdIcons.play : TdIcons.pause,
              iconSize: 30,
              label: paused ? LiveDistanceCopy.resume : LiveDistanceCopy.pause,
              onTap: paused ? controller.resume : controller.pause,
            ),
            TdHoldControl(
              label: paused
                  ? LiveDistanceCopy.holdToEnd
                  : LiveDistanceCopy.holdToStop,
              duration: LiveDistanceController.holdDuration,
              onStart: controller.beginHold,
              onProgress: (progress) =>
                  controller.holdProgress.value = progress,
              onCancel: controller.cancelHold,
              onComplete: controller.completeHold,
            ),
          ],
        ),
      ),
    );
  }
}
