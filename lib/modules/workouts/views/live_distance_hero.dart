import 'package:flutter/widgets.dart';

import 'package:heliolytics/modules/workouts/controllers/live_distance_controller.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_copy.dart';
import 'package:heliolytics/modules/workouts/views/workout_live_hero.dart';

/// The Live · distance hero: the pace, or the time while there is no pace to
/// show. The map view draws a shorter hero with only the number.
class LiveDistanceHero extends StatelessWidget {
  const LiveDistanceHero({
    super.key,
    required this.controller,
    required this.showNoHeart,
  });

  final LiveDistanceController controller;

  /// Draws the chip that says no heart rate comes in.
  final bool showNoHeart;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final noPace = controller.noPace;
    final bpm = controller.liveBpm;
    final caption = switch (state) {
      LiveDistanceState.paused => LiveDistanceCopy.pausedFor,
      LiveDistanceState.autoPaused => LiveDistanceCopy.stillFor,
      LiveDistanceState.findingGps => LiveDistanceCopy.timeCaption,
      _ when noPace => LiveDistanceCopy.timeCaption,
      LiveDistanceState.gpsWeak => LiveDistanceCopy.paceEstimated,
      _ when controller.distanceApproximate => LiveDistanceCopy.paceFromSteps,
      _ => LiveDistanceCopy.paceNow,
    };
    final clockSec = switch (state) {
      LiveDistanceState.paused => controller.pausedSec,
      LiveDistanceState.autoPaused => controller.stillSec,
      LiveDistanceState.findingGps => controller.elapsedSec,
      _ => noPace ? controller.elapsedSec : null,
    };
    final stillSince = controller.stillSince;
    return WorkoutLiveHero(
      short: state == LiveDistanceState.mapView,
      caption: caption,
      value: clockSec == null
          ? LiveDistanceCopy.pace(controller.paceSecPerKm)
          : LiveDistanceCopy.clock(clockSec),
      unit: clockSec == null ? LiveDistanceCopy.perKm : null,
      ticks: clockSec != null,
      chip: bpm != null
          ? WorkoutHeartChip(
              state == LiveDistanceState.paused
                  ? LiveDistanceCopy.pausedChipText(
                      bpm,
                      controller.pauseHrDropBpm,
                    )
                  : LiveDistanceCopy.zoneChip(bpm, controller.zone),
            )
          : showNoHeart
          ? const WorkoutNoHeartChip()
          : null,
      foot: switch (state) {
        LiveDistanceState.autoPaused =>
          stillSince == null
              ? null
              : LiveDistanceCopy.lastMovedText(stillSince),
        LiveDistanceState.findingGps => LiveDistanceCopy.distanceWaitsForGps,
        LiveDistanceState.locationOff => LiveDistanceCopy.noMapNoRoute,
        LiveDistanceState.paused => LiveDistanceCopy.keptOut,
        LiveDistanceState.gpsWeak when !noPace => LiveDistanceCopy.fromSteps,
        _ => switch (controller.averagePaceSecPerKm) {
          final int pace => LiveDistanceCopy.averagePace(pace),
          null => null,
        },
      },
      note: switch (state) {
        LiveDistanceState.paused => LiveDistanceCopy.breathe,
        LiveDistanceState.gpsWeak => LiveDistanceCopy.weakGpsNote,
        LiveDistanceState.locationOff => LiveDistanceCopy.phoneCantSeeYou,
        _ => null,
      },
    );
  }
}
