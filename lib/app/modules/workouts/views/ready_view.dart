// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_copy.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_goal_heroes.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_goal_tabs.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_header.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_interval_steppers.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_last_time.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_saved_plans.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_switches.dart';

/// Workouts › Ready: the sport's goal setup for the next session.
class ReadyView extends GetView<ReadyController> {
  const ReadyView({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Obx(() {
      final state = controller.state;
      return ClipRRect(
        borderRadius: BorderRadius.circular(TdSize.rScreen),
        child: ColoredBox(
          color: colors.bg,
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
                ReadyHeader(controller: controller),
                ReadyGoalTabs(controller: controller),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: TdSize.sp10,
                      children: _content(state),
                    ),
                  ),
                ),
                TdButton(
                  label: ReadyCopy.startLabel(
                    controller.sport,
                    controller.setup.value.goal,
                  ),
                  icon: TdIcons.play,
                  onPressed: controller.start,
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  List<Widget> _content(ReadyPageState state) {
    return switch (state) {
      ReadyPageState.distanceGoal => [
        ReadyDistanceHero(controller: controller),
        if (controller.lastWorkout.value != null)
          ReadyLastTime(controller: controller),
        ReadySwitches(controller: controller),
        if (controller.note != null) TdHandNote(controller.note!),
      ],
      ReadyPageState.timeGoal => [
        ReadyTimeHero(controller: controller),
        if (controller.lastWorkout.value != null)
          ReadyLastTime(controller: controller),
        ReadySwitches(controller: controller, showOutdoor: false),
        if (controller.note != null) TdHandNote(controller.note!),
      ],
      ReadyPageState.heartRateZoneGoal => [
        ReadyZoneHero(controller: controller),
        if (controller.lastWorkout.value != null)
          ReadyLastTime(controller: controller),
        ReadySwitches(controller: controller),
      ],
      ReadyPageState.runIntervals => [
        ReadyIntervalHero(controller: controller),
        ReadyIntervalSteppers(controller: controller),
        ReadySavedPlans(controller: controller),
      ],
      _ => const [],
    };
  }
}
