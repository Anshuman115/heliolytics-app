// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_banner.dart';
import 'package:heliolytics/core/widgets/components/td_modal_layer.dart';
import 'package:heliolytics/core/widgets/components/td_pill.dart';
import 'package:heliolytics/core/widgets/components/td_sheet_scope.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/td_screen.dart';
import 'package:heliolytics/modules/workouts/controllers/live_distance_controller.dart';
import 'package:heliolytics/modules/workouts/controllers/live_modes_controller.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_card.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_copy.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_finding_card.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_hero.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_map.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_signals.dart';
import 'package:heliolytics/modules/workouts/views/on_resume.dart';
import 'package:heliolytics/modules/workouts/views/workout_live_controls.dart';
import 'package:heliolytics/modules/workouts/views/workout_live_header.dart';
import 'package:heliolytics/modules/workouts/views/workout_save_banner.dart';
import 'package:heliolytics/modules/workouts/views/workout_stop_sheet.dart';
import 'package:heliolytics/modules/workouts/views/workout_ticker.dart';

/// The Live · distance screen: the workout as the phone records it.
class LiveDistanceView extends GetView<LiveDistanceController> {
  const LiveDistanceView({super.key});

  @override
  Widget build(BuildContext context) => WorkoutTicker(
    tick: controller.tick,
    interval: LiveModesController.tickInterval,
    child: Obx(() {
      final state = controller.state;
      final notice = _banner(state) ?? _saveBanner(state);
      final heartBanner = notice == null ? _heartRateBanner() : null;
      final banner = notice ?? heartBanner;
      final showsRoute = controller.usesRoute && _canShowMap(state);
      final map = showsRoute && controller.mapOpen.value;
      final stillSince = controller.stillSince;
      // The sheets sit outside TdScreen's Scaffold: the Material gives their text the theme's style instead of the debug underline.
      final ending = controller.endAsked.value;
      final still = state == LiveDistanceState.autoPaused && stillSince != null;
      final stop = ending
          ? WorkoutStopSheet.end(
              key: const ValueKey('end'),
              sportName: controller.sport.name,
              elapsedSec: controller.elapsedSec,
              paused: state == LiveDistanceState.paused,
              onEnd: controller.stop,
              onKeepGoing: controller.cancelEnd,
            )
          : still
          ? WorkoutStopSheet(
              key: const ValueKey('still'),
              title: LiveDistanceCopy.looksLikeYouStopped,
              subtitle: LiveDistanceCopy.stillSinceText(stillSince),
              endLabel: LiveDistanceCopy.endAtButton(stillSince),
              onEnd: controller.endAtStill,
              onKeepGoing: controller.keepGoing,
            )
          : null;
      final page = Stack(
        children: [
          TdScreen(
            bottom: WorkoutLiveControls(
              paused: state == LiveDistanceState.paused,
              onPause: controller.pause,
              onResume: controller.resume,
              onStop: controller.askEnd,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp10,
              children: [
                WorkoutLiveHeader(
                  sportName: controller.sport.name,
                  status: LiveDistanceCopy.status(
                    state: state,
                    batteryPercent: controller.batteryPercent.value,
                    accuracyM: controller.gpsAccuracyM,
                    showStrap: controller.heartRateReason == null,
                  ),
                  chip: LiveDistanceCopy.chip(state),
                  chipTone: switch (state) {
                    LiveDistanceState.paused => PillTone.ink,
                    LiveDistanceState.autoPaused ||
                    LiveDistanceState.findingGps => PillTone.well,
                    _ => PillTone.accent,
                  },
                ),
                ?banner,
                LiveDistanceHero(
                  controller: controller,
                  showNoHeart:
                      controller.heartRateMissing && heartBanner == null,
                ),
                if (!map && _showDistance(state))
                  LiveDistanceCard(controller: controller),
                if (map) LiveDistanceMapCard(controller: controller),
                if (state == LiveDistanceState.findingGps)
                  const LiveDistanceFindingCard(),
                if (!map && _showSignals(state))
                  LiveDistanceSignals(controller: controller),
                if (showsRoute && !map)
                  LiveDistanceMapHint(controller: controller),
                if (map) const LiveDistanceViewDots(),
                const Spacer(),
              ],
            ),
          ),
          TdModalLayer(
            label: stop?.title ?? '',
            onDismiss: stop?.onKeepGoing,
            child: stop,
          ),
        ],
      );
      return OnResume(
        onResume: () => unawaited(controller.recheckLocation()),
        child: TdSheetScope(
          open: stop != null,
          onClose: stop?.onKeepGoing,
          child: page,
        ),
      );
    }),
  );

  Widget? _banner(LiveDistanceState state) => switch (state) {
    LiveDistanceState.gpsWeak => const TdBanner(
      icon: TdIcons.satellite,
      title: LiveDistanceCopy.gpsWeakTitle,
      subtitle: LiveDistanceCopy.gpsWeakBody,
      size: TdBannerSize.compact,
      radius: TdSize.r22,
    ),
    LiveDistanceState.locationOff => TdBanner(
      icon: TdIcons.mapPinOff,
      title: LiveDistanceCopy.locationOffTitle,
      subtitle: LiveDistanceCopy.locationOffBody,
      actionLabel: LiveDistanceCopy.turnOn,
      onAction: controller.requestLocation,
      size: TdBannerSize.compact,
      radius: TdSize.r22,
    ),
    _ => null,
  };

  /// Shows in every state, so a paused workout says it is not saved too.
  Widget? _saveBanner(LiveDistanceState state) => workoutSaveBanner(
    paused: state == LiveDistanceState.paused,
    offline: controller.offline,
    notSaved: controller.notSaved.value,
    retrying: controller.retrying,
    error: controller.retryError,
    onRetry: controller.retry,
  );

  Widget? _heartRateBanner() => switch (controller.heartRateReason) {
    final String reason => TdBanner(
      icon: TdIcons.heart,
      title: LiveDistanceCopy.noHeartRate,
      subtitle: reason,
      size: TdBannerSize.compact,
      radius: TdSize.r22,
    ),
    null => null,
  };

  bool _showDistance(LiveDistanceState state) =>
      state != LiveDistanceState.findingGps && controller.distanceM != null;

  bool _showSignals(LiveDistanceState state) =>
      state != LiveDistanceState.autoPaused;

  /// The states the route hint and the open map are drawn in.
  bool _canShowMap(LiveDistanceState state) => switch (state) {
    LiveDistanceState.recording ||
    LiveDistanceState.mapView ||
    LiveDistanceState.paused ||
    LiveDistanceState.gpsWeak ||
    LiveDistanceState.offline ||
    LiveDistanceState.notSaved => true,
    _ => false,
  };
}
