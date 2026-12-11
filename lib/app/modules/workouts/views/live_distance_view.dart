// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_banner.dart';
import 'package:heliolytics/app/core/widgets/components/td_toast.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/workouts/controllers/live_distance_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/live_distance_controls.dart';
import 'package:heliolytics/app/modules/workouts/views/live_distance_copy.dart';
import 'package:heliolytics/app/modules/workouts/views/live_distance_finding_card.dart';
import 'package:heliolytics/app/modules/workouts/views/live_distance_header.dart';
import 'package:heliolytics/app/modules/workouts/views/live_distance_hero.dart';
import 'package:heliolytics/app/modules/workouts/views/live_distance_hold_bar.dart';
import 'package:heliolytics/app/modules/workouts/views/live_distance_laps.dart';
import 'package:heliolytics/app/modules/workouts/views/live_distance_map.dart';
import 'package:heliolytics/app/modules/workouts/views/live_distance_progress.dart';
import 'package:heliolytics/app/modules/workouts/views/live_distance_signals.dart';
import 'package:heliolytics/app/modules/workouts/views/live_distance_stop_sheet.dart';

/// The Live · distance screen: the workout as the phone records it.
class LiveDistanceView extends GetView<LiveDistanceController> {
  const LiveDistanceView({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Obx(() {
      final state = controller.state;
      final banner = _banner(state);
      return ClipRRect(
        borderRadius: BorderRadius.circular(TdSize.rScreen),
        child: ColoredBox(
          color: colors.bg,
          child: Stack(
            children: [
              Padding(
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
                    LiveDistanceHeader(controller: controller),
                    if (banner != null) banner,
                    LiveDistanceHero(controller: controller),
                    if (_showProgress(state))
                      LiveDistanceProgress(controller: controller),
                    if (state == LiveDistanceState.lapMarked)
                      LiveDistanceLaps(controller: controller),
                    if (state == LiveDistanceState.mapView)
                      LiveDistanceMapCard(controller: controller),
                    if (state == LiveDistanceState.findingGps)
                      const LiveDistanceFindingCard(),
                    if (_showSignals(state))
                      LiveDistanceSignals(controller: controller),
                    if (_showMapHint(state))
                      LiveDistanceMapHint(controller: controller),
                    if (state == LiveDistanceState.mapView)
                      const LiveDistanceViewDots(),
                    const Spacer(),
                    if (state == LiveDistanceState.holdToStop)
                      LiveDistanceHoldBar(controller: controller)
                    else ...[
                      if (state == LiveDistanceState.lapMarked) _lapToast(),
                      LiveDistanceControls(controller: controller),
                    ],
                  ],
                ),
              ),
              if (state == LiveDistanceState.autoPaused)
                LiveDistanceStopSheet(controller: controller),
            ],
          ),
        ),
      );
    });
  }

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
      subtitle: LiveDistanceCopy.notSavedBody,
      actionLabel: LiveDistanceCopy.retry,
      onAction: controller.retry,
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

  bool _showProgress(LiveDistanceState state) =>
      state != LiveDistanceState.findingGps &&
      state != LiveDistanceState.mapView &&
      controller.distanceM != null &&
      controller.kmGoal > 0;

  bool _showSignals(LiveDistanceState state) =>
      state != LiveDistanceState.mapView &&
      state != LiveDistanceState.autoPaused;

  bool _showMapHint(LiveDistanceState state) => switch (state) {
    LiveDistanceState.recording ||
    LiveDistanceState.paused ||
    LiveDistanceState.holdToStop ||
    LiveDistanceState.gpsWeak ||
    LiveDistanceState.offline ||
    LiveDistanceState.notSaved => true,
    _ => false,
  };

  Widget _lapToast() => TdToast(
    icon: TdIcons.flag,
    label: LiveDistanceCopy.lapMarked(
      controller.laps.length,
      controller.latestLapSec ?? 0,
    ),
    size: TdToastSize.card,
  );
}
