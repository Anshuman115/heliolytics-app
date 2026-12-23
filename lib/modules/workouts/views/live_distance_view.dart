// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_banner.dart';
import 'package:heliolytics/core/widgets/components/td_sheet_scope.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/td_screen.dart';
import 'package:heliolytics/modules/workouts/controllers/live_distance_controller.dart';
import 'package:heliolytics/modules/workouts/controllers/live_modes_controller.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_card.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_copy.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_finding_card.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_header.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_hero.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_map.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_signals.dart';
import 'package:heliolytics/modules/workouts/views/on_resume.dart';
import 'package:heliolytics/modules/workouts/views/workout_live_controls.dart';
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
      final banner = _banner(state) ?? _heartRateBanner();
      final showsRoute = controller.usesRoute && _canShowMap(state);
      final map = showsRoute && controller.mapOpen.value;
      final stillSince = controller.stillSince;
      // The sheets sit outside TdScreen's Scaffold: the Material gives their text the theme's style instead of the debug underline.
      final ending = controller.endAsked.value;
      final still = state == LiveDistanceState.autoPaused && stillSince != null;
      final page = Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            TdScreen(
              bottom: WorkoutLiveControls(
                paused:
                    state == LiveDistanceState.paused ||
                    state == LiveDistanceState.autoPaused,
                onPause: controller.pause,
                onResume: controller.resume,
                onStop: controller.askEnd,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp10,
                children: [
                  LiveDistanceHeader(controller: controller),
                  if (banner != null) banner,
                  LiveDistanceHero(controller: controller),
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
            if (ending)
              WorkoutStopSheet.end(
                sportName: controller.sport.name,
                elapsedSec: controller.elapsedSec,
                paused: state == LiveDistanceState.paused,
                onEnd: controller.stop,
                onKeepGoing: controller.cancelEnd,
              )
            else if (still)
              WorkoutStopSheet(
                title: LiveDistanceCopy.looksLikeYouStopped,
                subtitle: LiveDistanceCopy.stillSinceText(stillSince),
                note: controller.note,
                endLabel: LiveDistanceCopy.endAtButton(stillSince),
                onEnd: controller.endAtStill,
                onKeepGoing: controller.keepGoing,
              ),
          ],
        ),
      );
      return OnResume(
        onResume: () => unawaited(controller.recheckLocation()),
        child: TdSheetScope(
          open: ending || still,
          onClose: ending ? controller.cancelEnd : controller.keepGoing,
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
    LiveDistanceState.offline => const TdBanner(
      icon: TdIcons.cloudOff,
      title: LiveDistanceCopy.offlineTitle,
      subtitle: LiveDistanceCopy.offlineBody,
      size: TdBannerSize.compact,
      radius: TdSize.r22,
    ),
    LiveDistanceState.notSaved => TdBanner(
      icon: TdIcons.triangleAlert,
      title: LiveDistanceCopy.notSavedTitle,
      subtitle: switch (controller.retryError) {
        final Object error => LiveDistanceCopy.retryFailed(error),
        null => LiveDistanceCopy.notSavedBody,
      },
      actionLabel: controller.retrying
          ? LiveDistanceCopy.saving
          : LiveDistanceCopy.retry,
      onAction: controller.retrying ? null : controller.retry,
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

  Widget? _heartRateBanner() => switch (controller.heartRateReason) {
    final String reason => TdBanner(
      icon: TdIcons.heart,
      title: LiveDistanceCopy.noHeartRateTitle,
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
