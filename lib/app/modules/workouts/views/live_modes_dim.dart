// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/workouts/controllers/live_modes_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/live_modes_copy.dart';

/// The mind and body frame with the screen dimmed: the time, the drop and the
/// tap hint, on the dark surface.
class LiveModesDim extends StatelessWidget {
  const LiveModesDim({super.key, required this.controller});

  final LiveModesController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: controller.wake,
      child: ColoredBox(
        color: colors.navon,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            TdSize.sp16,
            TdSize.sp18,
            TdSize.sp16,
            TdSize.sp16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp10,
            children: [
              Opacity(
                opacity: 0.3,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    TdSize.sp2,
                    TdSize.sp4,
                    TdSize.sp2,
                    TdSize.sp2,
                  ),
                  child: Row(
                    spacing: TdSize.sp10,
                    children: [
                      Icon(TdIcons.chevronDown, size: 18, color: colors.ac),
                      Text(
                        controller.sport.name,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsBodyLg,
                          fontWeight: TdWeight.fwBold,
                          color: colors.ac,
                          height: 19 / TdSize.fsBodyLg,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              Column(
                spacing: TdSize.sp6,
                children: [
                  Opacity(
                    opacity: 0.5,
                    child: Text(
                      LiveModesCopy.ofMinutes(controller.mindTargetMinutes),
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsCaption,
                        fontWeight: TdWeight.fwMedium,
                        color: colors.ac,
                        letterSpacing: TdSize.lsCaps,
                        height: 14 / TdSize.fsCaption,
                      ),
                    ),
                  ),
                  Opacity(
                    opacity: 0.85,
                    child: Text(
                      LiveModesCopy.clock(controller.elapsedSec),
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsHero,
                        fontWeight: TdWeight.fwBold,
                        color: colors.ac,
                        letterSpacing: -5,
                        height: 0.9,
                      ),
                    ),
                  ),
                  Opacity(
                    opacity: 0.45,
                    child: Text(
                      LiveModesCopy.bpmDown(
                        controller.bpm,
                        controller.bpmDownFromStart,
                      ),
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsLabel,
                        fontWeight: TdWeight.fwMedium,
                        color: colors.ac,
                        height: 17 / TdSize.fsLabel,
                      ),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Opacity(
                opacity: 0.4,
                child: Column(
                  spacing: TdSize.sp10,
                  children: [
                    Icon(TdIcons.hand, size: 20, color: colors.ac),
                    Text(
                      LiveModesCopy.tapToLightUp,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsSm,
                        fontWeight: TdWeight.fwMedium,
                        color: colors.ac,
                        height: 15 / TdSize.fsSm,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}
