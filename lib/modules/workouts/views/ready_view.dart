// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/modules/workouts/views/on_resume.dart';
import 'package:heliolytics/modules/workouts/views/ready_buzz_sheet.dart';
import 'package:heliolytics/modules/workouts/views/ready_copy.dart';
import 'package:heliolytics/modules/workouts/views/ready_header.dart';
import 'package:heliolytics/modules/workouts/views/ready_hero_card.dart';
import 'package:heliolytics/modules/workouts/views/ready_last_time.dart';
import 'package:heliolytics/modules/workouts/views/ready_setup_card.dart';
import 'package:heliolytics/modules/workouts/views/ready_status_views.dart';
import 'package:heliolytics/modules/workouts/views/running_workout_dialog.dart';

/// Workouts › Ready: the last time the sport was done, and the start button.
class ReadyView extends GetView<ReadyController> {
  const ReadyView({super.key});

  static const Set<ReadyPageState> _problemStates = {
    ReadyPageState.strapNotConnected,
    ReadyPageState.error,
    ReadyPageState.offline,
    ReadyPageState.locationOff,
  };

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.state;
      final banner = _banner(state);
      final lastStartedAt = controller.lastStartedAt;
      final screen = TdScreen(
        bottom: TdButton(
          label: state == ReadyPageState.strapNotConnected
              ? ReadyCopy.startAnyway
              : ReadyCopy.startLabel(
                  controller.sport,
                  outdoor: controller.setup.value.outdoor,
                ),
          icon: TdIcons.play,
          onPressed: () => unawaited(_start()),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            ReadyHeader(controller: controller),
            if (banner != null) banner,
            ReadyHeroCard(sport: controller.sport),
            switch (state) {
              ReadyPageState.loading => const ReadyLastTimeSkeleton(),
              ReadyPageState.error => ReadyMissingLastTime(
                labels: [
                  for (final figure in controller.lastTimeFigures.take(3))
                    ReadyCopy.figureLabel(figure),
                ],
              ),
              _ => ReadyLastTime(controller: controller),
            },
            ReadySetupCard(controller: controller),
            if (lastStartedAt != null)
              TdHandNote(ReadyCopy.beatWeekday(lastStartedAt)),
          ],
        ),
      );
      final buzzSheet = controller.buzzSheetOpen.value;
      // The sheet sits outside TdScreen's Scaffold: the Material gives its
      // text the theme's style instead of the debug underline.
      final body = TdSheetScope(
        open: buzzSheet,
        onClose: controller.closeBuzzSheet,
        child: Material(
          type: MaterialType.transparency,
          child: Stack(
            fit: StackFit.expand,
            children: [
              screen,
              if (buzzSheet) ReadyBuzzSheet(controller: controller),
            ],
          ),
        ),
      );
      final page = _problemStates.contains(state)
          ? DayTone(state: TdDayState.off, child: body)
          : body;
      return OnResume(
        onResume: () => unawaited(controller.recheckLocation()),
        child: page,
      );
    });
  }

  /// Starts, but asks first while a workout of another sport is running.
  Future<void> _start() async {
    final running = controller.runningOther;
    if (running == null) {
      controller.beginWorkout();
      return;
    }
    final choice = await Get.dialog<RunningWorkoutChoice>(
      RunningWorkoutDialog(running: running),
    );
    switch (choice) {
      case RunningWorkoutChoice.open:
        controller.openRunning(running);
      case RunningWorkoutChoice.end:
        await controller.endRunningAndBegin();
      case null:
        break;
    }
  }

  Widget? _banner(ReadyPageState state) => switch (state) {
    ReadyPageState.strapNotConnected => TdBanner(
      icon: TdIcons.bluetoothOff,
      title: ReadyCopy.strapNotConnected,
      subtitle: controller.live.value.errorMessage ?? ReadyCopy.strapSyncSub,
      actionLabel: controller.connecting.value
          ? ReadyCopy.connecting
          : ReadyCopy.connect,
      onAction: controller.connecting.value ? null : controller.connect,
      size: TdBannerSize.compact,
    ),
    ReadyPageState.error => TdBanner(
      icon: TdIcons.cloudOff,
      title: ReadyCopy.lastTimeFailed,
      subtitle: ReadyCopy.lastTimeFailedSub,
      actionLabel: ReadyCopy.retry,
      onAction: controller.loadLastTime,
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
    ReadyPageState.strapBatteryLow => TdBanner(
      icon: TdIcons.triangleAlert,
      title: ReadyCopy.strapBatteryLow(controller.batteryPercent.value ?? 0),
      subtitle: ReadyCopy.strapBatterySub,
      size: TdBannerSize.compact,
    ),
    ReadyPageState.loading || ReadyPageState.free => null,
  };
}
