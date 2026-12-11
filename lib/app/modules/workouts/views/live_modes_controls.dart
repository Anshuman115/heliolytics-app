// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_round_control.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/modules/workouts/controllers/live_modes_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/live_modes_copy.dart';

/// The bottom row of the modes screen: the mode action, pause or resume, and
/// the hold-to-stop button.
class LiveModesControls extends StatelessWidget {
  const LiveModesControls({super.key, required this.controller});

  final LiveModesController controller;

  @override
  Widget build(BuildContext context) {
    final paused = controller.sessionState == WorkoutSessionState.paused;
    return SizedBox(
      height: 96,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: TdSize.sp6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _action(paused),
            TdRoundControl(
              size: 76,
              fill: RoundControlFill.accent,
              icon: paused ? TdIcons.play : TdIcons.pause,
              iconSize: 30,
              label: paused ? LiveModesCopy.resume : LiveModesCopy.pause,
              onTap: paused ? controller.resume : controller.pause,
            ),
            TdHoldControl(
              label: LiveModesCopy.holdToStop,
              onComplete: controller.stop,
            ),
          ],
        ),
      ),
    );
  }

  Widget _action(bool paused) {
    if (paused) return const SizedBox(width: 92, height: 60);
    final mode = controller.mode;
    final state = controller.state;
    final (icon, label, action) = switch (mode) {
      LiveMode.runIntervals => (
        TdIcons.skipForward,
        LiveModesCopy.skip,
        controller.markRep,
      ),
      LiveMode.hiit => (
        TdIcons.skipForward,
        LiveModesCopy.skip,
        controller.skipInterval,
      ),
      LiveMode.strengthRest => (
        TdIcons.skipForward,
        LiveModesCopy.skipRest,
        controller.skipRest,
      ),
      LiveMode.strengthSet => (
        TdIcons.skipForward,
        LiveModesCopy.skip,
        controller.skipSet,
      ),
      LiveMode.games => (
        TdIcons.skipForward,
        LiveModesCopy.endPeriodLabel(controller.periodSplit),
        controller.endPeriod,
      ),
      LiveMode.mindBody => (null, '', null),
      LiveMode.indoorCardio => (
        TdIcons.flag,
        LiveModesCopy.lap,
        controller.lap,
      ),
    };
    if (state == LiveModesState.strapAway) {
      return TdRoundControl(
        size: 60,
        fill: RoundControlFill.card,
        icon: TdIcons.flag,
        iconSize: 22,
        label: LiveModesCopy.lap,
        onTap: controller.lap,
      );
    }
    if (icon == null) return const SizedBox(width: 92, height: 60);
    return TdRoundControl(
      size: 60,
      fill: RoundControlFill.card,
      icon: icon,
      iconSize: 22,
      label: label,
      onTap: action,
    );
  }
}
