// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_copy.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_goal_heroes.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_goal_tabs.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_header.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_interval_steppers.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_last_time.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_option_cards.dart';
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
                _tabs(),
                if (state == ReadyPageState.gamePeriods) _periodTabs(),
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
                    outdoor: controller.setup.value.outdoor,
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

  Widget _tabs() {
    final setup = controller.setup.value;
    return switch (controller.sport.family) {
      SportFamily.distance ||
      SportFamily.indoorCardio => ReadyGoalTabs(controller: controller),
      SportFamily.strengthIntervals when controller.isHiit => ReadyModeTabs(
        labels: [
          for (final mode in controller.hiitModes)
            ReadyCopy.hiitModeLabel(mode),
        ],
        selectedIndex: controller.hiitModes.indexOf(setup.hiitMode),
        onSelected: (index) =>
            controller.setHiitMode(controller.hiitModes[index]),
      ),
      SportFamily.strengthIntervals => ReadyModeTabs(
        labels: [
          for (final mode in controller.strengthModes)
            ReadyCopy.strengthModeLabel(mode),
        ],
        selectedIndex: controller.strengthModes.indexOf(setup.strengthMode),
        onSelected: (index) =>
            controller.setStrengthMode(controller.strengthModes[index]),
      ),
      SportFamily.games => ReadyModeTabs(
        labels: [
          for (final mode in controller.gameModes)
            ReadyCopy.gameModeLabel(mode),
        ],
        selectedIndex: controller.gameModes.indexOf(setup.gameMode),
        onSelected: (index) =>
            controller.setGameMode(controller.gameModes[index]),
      ),
      SportFamily.mindBody => ReadyModeTabs(
        labels: [
          for (final mode in controller.mindModes)
            ReadyCopy.mindModeLabel(mode),
        ],
        selectedIndex: controller.mindModes.indexOf(setup.mindMode),
        onSelected: (index) =>
            controller.setMindMode(controller.mindModes[index]),
      ),
      SportFamily.other => ReadyGoalTabs(controller: controller),
    };
  }

  Widget _periodTabs() {
    final split = controller.setup.value.gameSplit ?? PeriodSplit.halves;
    return ReadyModeTabs(
      labels: [
        for (final option in controller.gameSplits)
          ReadyCopy.splitLabel(option),
      ],
      selectedIndex: controller.gameSplits.indexOf(split),
      onSelected: (index) =>
          controller.setGameSplit(controller.gameSplits[index]),
    );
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
      ReadyPageState.indoorOutdoorOff => [
        ReadyDistanceHero(controller: controller, indoor: true),
        if (controller.lastWorkout.value != null)
          ReadyLastTime(controller: controller),
        ReadySwitches(controller: controller, outdoorSub: ReadyCopy.indoorSub),
        const TdHandNote(ReadyCopy.treadmillToday),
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
      ReadyPageState.strengthPlan => [
        ReadyStrengthHero(controller: controller),
        if (controller.lastWorkout.value != null)
          ReadyLastTime(controller: controller),
        ReadyStrengthOptions(controller: controller),
      ],
      ReadyPageState.hiitTimed => [
        ReadyHiitTimedHero(controller: controller),
        if (controller.lastWorkout.value != null)
          ReadyLastTime(controller: controller),
        ReadyHiitTimedOptions(controller: controller),
      ],
      ReadyPageState.hiitEveryMinute => [
        ReadyHiitEveryMinuteHero(controller: controller),
        if (controller.lastWorkout.value != null)
          ReadyLastTime(controller: controller),
        ReadyHiitEveryMinuteOptions(controller: controller),
      ],
      ReadyPageState.gamePeriods => [
        ReadyGameHero(controller: controller),
        ReadyGameSteppers(controller: controller),
        const TdHandNote(ReadyCopy.phoneInBag),
      ],
      ReadyPageState.mindAndBody => [
        ReadyMindHero(controller: controller),
        if (controller.lastWorkout.value != null)
          ReadyLastTime(controller: controller),
        ReadyMindSwitch(controller: controller),
        const TdHandNote(ReadyCopy.breatheSlow),
      ],
      ReadyPageState.lastTimeFigures => [
        ReadyNoGoalHero(controller: controller),
        ReadyLastTime(controller: controller, fullDate: true),
        ReadySwitches(controller: controller),
        if (controller.lastWeekdayLong != null)
          TdHandNote(ReadyCopy.beatWeekday(controller.lastWeekdayLong)),
      ],
      _ => const [],
    };
  }
}
