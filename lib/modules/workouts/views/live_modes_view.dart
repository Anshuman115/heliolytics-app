// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_modal_layer.dart';
import 'package:heliolytics/core/widgets/components/td_pill.dart';
import 'package:heliolytics/core/widgets/components/td_sheet_scope.dart';
import 'package:heliolytics/core/widgets/td_screen.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/modules/workouts/controllers/live_modes_controller.dart';
import 'package:heliolytics/modules/workouts/views/live_modes_copy.dart';
import 'package:heliolytics/modules/workouts/views/live_modes_signals.dart';
import 'package:heliolytics/modules/workouts/views/live_modes_strap.dart';
import 'package:heliolytics/modules/workouts/views/workout_live_controls.dart';
import 'package:heliolytics/modules/workouts/views/workout_live_header.dart';
import 'package:heliolytics/modules/workouts/views/workout_live_hero.dart';
import 'package:heliolytics/modules/workouts/views/workout_save_banner.dart';
import 'package:heliolytics/modules/workouts/views/workout_stop_sheet.dart';
import 'package:heliolytics/modules/workouts/views/workout_ticker.dart';

/// The Live · modes screen: a workout in progress of any sport but distance.
class LiveModesView extends GetView<LiveModesController> {
  const LiveModesView({super.key});

  @override
  Widget build(BuildContext context) =>
      WorkoutTicker(
        tick: controller.tick,
        interval: LiveModesController.tickInterval,
        child: Obx(_body),
      );

  Widget _body() {
    final paused = controller.sessionState == WorkoutSessionState.paused;
    final stop = controller.endAsked.value
        ? WorkoutStopSheet.end(
            sportName: controller.sport.name,
            elapsedSec: controller.elapsedSec ?? 0,
            paused: paused,
            onEnd: controller.stop,
            onKeepGoing: controller.keepGoing,
          )
        : null;
    return TdSheetScope(
      open: stop != null,
      onClose: controller.keepGoing,
      child: Stack(
        children: [
          TdScreen(
            bottom: WorkoutLiveControls(
              paused: paused,
              onPause: controller.pause,
              onResume: controller.resume,
              onStop: controller.askEnd,
            ),
            child: _page(paused),
          ),
          TdModalLayer(
            label: stop?.title ?? '',
            onDismiss: controller.keepGoing,
            child: stop,
          ),
        ],
      ),
    );
  }

  Widget _page(bool paused) {
    final away = controller.state == LiveModesState.strapAway;
    final bpm = controller.liveBpm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        WorkoutLiveHeader(
          sportName: controller.sport.name,
          status: LiveModesCopy.status(controller),
          chip: paused ? LiveModesCopy.pausedChip : LiveModesCopy.rec,
          chipTone: paused ? PillTone.ink : PillTone.accent,
        ),
        ?workoutSaveBanner(
          paused: paused,
          offline: controller.offline,
          notSaved: controller.notSaved,
          retrying: controller.retrying,
          error: controller.retryError,
          onRetry: controller.retryUpload,
        ),
        if (away) LiveModesStrapStrip(controller: controller, paused: paused),
        WorkoutLiveHero(
          ticks: true,
          caption: LiveModesCopy.timeCaption,
          chip: away
              ? const WorkoutNoHeartChip()
              : bpm == null
              ? null
              : WorkoutHeartChip(LiveModesCopy.zoneChip(bpm, controller.zone)),
          value: LiveModesCopy.clock(controller.elapsedSec),
          foot: away
              ? LiveModesCopy.heartRatePaused
              : LiveModesCopy.average(controller.averageBpm),
          note: away ? LiveModesCopy.fillsInLater : null,
        ),
        if (away)
          const LiveModesHeartWaiting()
        else
          LiveModesHeart(controller: controller),
        LiveModesSignals(controller: controller),
      ],
    );
  }
}
