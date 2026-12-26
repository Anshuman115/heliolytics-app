// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_round_control.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';

/// The bottom row of every live workout: pause or resume in the middle, and
/// Stop on the right.
class WorkoutLiveControls extends StatelessWidget {
  const WorkoutLiveControls({
    super.key,
    required this.paused,
    required this.onPause,
    required this.onResume,
    required this.onStop,
  });

  static const String pause = 'Pause';
  static const String resume = 'Resume';
  static const String stop = 'Stop';

  final bool paused;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 96),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: TdSize.sp6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // Keeps the pause button in the middle.
            const SizedBox(width: 92),
            TdRoundControl(
              size: 76,
              fill: RoundControlFill.accent,
              icon: paused ? TdIcons.play : TdIcons.pause,
              iconSize: 30,
              label: paused ? resume : pause,
              onTap: paused ? onResume : onPause,
            ),
            TdRoundControl(
              size: 60,
              fill: RoundControlFill.ink,
              radius: TdSize.rChip,
              icon: TdIcons.square,
              iconSize: 22,
              label: stop,
              onTap: onStop,
            ),
          ],
        ),
      ),
    );
  }
}
