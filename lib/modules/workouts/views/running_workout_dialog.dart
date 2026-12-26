// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/modules/workouts/views/ready_copy.dart';

enum RunningWorkoutChoice { open, end }

/// Asked by Start while a workout of another sport is still running, in the
/// Bluetooth-off dialog's style.
class RunningWorkoutDialog extends StatelessWidget {
  const RunningWorkoutDialog({super.key, required this.running});

  final Sport running;

  static const double _width = 300;
  static const double _buttonHeight = 44;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final end = TdButton(
      label: ReadyCopy.endIt,
      kind: ButtonKind.secondary,
      height: _buttonHeight,
      radius: TdSize.rXl,
      onPressed: () => Navigator.of(context).pop(RunningWorkoutChoice.end),
    );
    final open = TdButton(
      label: ReadyCopy.goToWorkout,
      icon: TdIcons.play,
      height: _buttonHeight,
      radius: TdSize.rXl,
      onPressed: () => Navigator.of(context).pop(RunningWorkoutChoice.open),
    );
    return Center(
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          width: _width,
          padding: const EdgeInsets.fromLTRB(
            TdSize.sp20,
            TdSize.sp20,
            TdSize.sp20,
            TdSize.sp18,
          ),
          decoration: BoxDecoration(
            color: td.card,
            borderRadius: BorderRadius.circular(TdSize.r24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp10,
            children: [
              Text(
                ReadyCopy.endRunningTitle(running),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsValue,
                  fontWeight: TdWeight.fwBold,
                  color: td.ink,
                  letterSpacing: -0.4,
                ),
              ),
              Text(
                ReadyCopy.endRunningBody,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsSm,
                  color: td.mut,
                ),
              ),
              if (tdLargeText(context)) ...[
                end,
                open,
              ] else
                Row(
                  spacing: TdSize.sp8,
                  children: [Expanded(child: end), Expanded(child: open)],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
