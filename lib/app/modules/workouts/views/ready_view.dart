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
import 'package:heliolytics/app/modules/workouts/views/ready_status_views.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_switches.dart';

/// Workouts › Ready: the sport's goal setup for the next session.
class ReadyView extends GetView<ReadyController> {
  const ReadyView({super.key});

  static const Set<ReadyPageState> _problemStates = {
    ReadyPageState.strapNotConnected,
    ReadyPageState.error,
    ReadyPageState.offline,
    ReadyPageState.locationOff,
    ReadyPageState.saveFailed,
  };

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state;
      final frame = _frame(state);
      final showSheet =
          state == ReadyPageState.saveIntervalsSheet ||
          state == ReadyPageState.savingIntervals ||
          state == ReadyPageState.saveFailed;
      final banner = _banner(state);
      Widget page = Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(TdSize.rScreen),
            child: Builder(
              builder: (context) {
                final colors = context.td;
                return ColoredBox(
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
                        if (banner != null) banner,
                        _tabs(state),
                        if (frame == ReadyPageState.gamePeriods) _periodTabs(),
                        Expanded(
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: TdSize.sp10,
                              children: _content(state),
                            ),
                          ),
                        ),
                        if (state == ReadyPageState.intervalsSaved)
                          const TdToast(
                            icon: TdIcons.check,
                            label: ReadyCopy.intervalsSaved,
                          ),
                        TdButton(
                          label: _startLabel(state),
                          icon: TdIcons.play,
                          onPressed: controller.beginWorkout,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          if (showSheet)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: controller.closeSaveSheet,
                child: Builder(
                  builder: (context) => ColoredBox(
                    color: context.td.onac.withValues(alpha: 0.45),
                  ),
                ),
              ),
            ),
          if (showSheet)
            Align(
              alignment: Alignment.bottomCenter,
              child: ReadySaveSheet(controller: controller),
            ),
        ],
      );
      if (_problemStates.contains(state)) {
        page = DayTone(state: TdDayState.off, child: page);
      }
      return page;
    });
  }

  ReadyPageState _frame(ReadyPageState state) {
    return switch (state) {
      ReadyPageState.strapNotConnected ||
      ReadyPageState.offline ||
      ReadyPageState.locationOff => controller.frameState,
      ReadyPageState.saveIntervalsSheet ||
      ReadyPageState.savingIntervals ||
      ReadyPageState.intervalsSaved ||
      ReadyPageState.saveFailed => ReadyPageState.runIntervals,
      _ => state,
    };
  }

  Widget? _banner(ReadyPageState state) {
    return switch (state) {
      ReadyPageState.strapNotConnected => TdBanner(
        icon: TdIcons.bluetoothOff,
        title: ReadyCopy.strapNotConnected,
        subtitle: ReadyCopy.strapSyncSub,
        actionLabel: ReadyCopy.connect,
        onAction: controller.startLive,
        size: TdBannerSize.compact,
      ),
      ReadyPageState.error => TdBanner(
        icon: TdIcons.cloudOff,
        title: ReadyCopy.plansFailed,
        subtitle: ReadyCopy.plansFailedSub,
        actionLabel: ReadyCopy.retry,
        onAction: controller.retryPlans,
        size: TdBannerSize.compact,
      ),
      ReadyPageState.locationOff => TdBanner(
        icon: TdIcons.mapPinOff,
        title: ReadyCopy.locationOffTitle,
        subtitle: ReadyCopy.locationOffBannerSub,
        actionLabel: ReadyCopy.turnOn,
        onAction: controller.requestLocation,
        size: TdBannerSize.compact,
      ),
      ReadyPageState.offline => const TdBanner(
        icon: TdIcons.wifiOff,
        title: ReadyCopy.offline,
        subtitle: ReadyCopy.offlineSub,
        size: TdBannerSize.compact,
      ),
      _ => null,
    };
  }

  String _startLabel(ReadyPageState state) {
    if (state == ReadyPageState.strapNotConnected) {
      return ReadyCopy.startAnyway;
    }
    return ReadyCopy.startLabel(
      controller.sport,
      controller.setup.value.goal,
      outdoor: controller.setup.value.outdoor,
    );
  }

  Widget _tabs(ReadyPageState state) {
    final setup = controller.setup.value;
    return switch (controller.sport.family) {
      SportFamily.distance || SportFamily.indoorCardio => ReadyGoalTabs(
        controller: controller,
        selected: state == ReadyPageState.error ? DistanceGoal.none : null,
      ),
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
      ReadyPageState.loadingSavedPlans => [
        ReadyLoadingPlans(
          caption: ReadyCopy.goalCaption(controller.setup.value.goal),
        ),
        const ReadyLastTimeSkeleton(),
        ReadySwitches(controller: controller),
      ],
      ReadyPageState.error => [
        ReadyNoGoalHero(controller: controller),
        const ReadyMissingLastTime(),
        ReadySwitches(controller: controller),
      ],
      ReadyPageState.saveIntervalsSheet ||
      ReadyPageState.savingIntervals ||
      ReadyPageState.saveFailed => _frameContent(ReadyPageState.runIntervals),
      _ => _frameContent(_frame(state)),
    };
  }

  List<Widget> _frameContent(ReadyPageState frame) {
    return switch (frame) {
      ReadyPageState.distanceGoal => [
        ReadyDistanceHero(controller: controller),
        if (controller.lastWorkout.value != null)
          ReadyLastTime(controller: controller),
        ReadySwitches(
          controller: controller,
          outdoorSub: controller.state == ReadyPageState.locationOff
              ? ReadyCopy.locationOffSub
              : ReadyCopy.outdoorSub,
        ),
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
        if (controller.lastStartedAt != null)
          TdHandNote(ReadyCopy.beatWeekday(controller.lastStartedAt)),
      ],
      _ => const [],
    };
  }
}
