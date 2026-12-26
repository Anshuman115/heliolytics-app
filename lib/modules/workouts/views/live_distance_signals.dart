import 'package:flutter/widgets.dart';

import 'package:heliolytics/modules/workouts/controllers/live_distance_controller.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_copy.dart';
import 'package:heliolytics/modules/workouts/views/workout_tiles.dart';

/// The three metric tiles under the hero: time, average heart rate and
/// calories. The pace takes the time's place while the hero shows the time.
class LiveDistanceSignals extends StatelessWidget {
  const LiveDistanceSignals({super.key, required this.controller});

  final LiveDistanceController controller;

  @override
  Widget build(BuildContext context) {
    final averageHr = (
      label: LiveDistanceCopy.avgHr,
      value: controller.averageBpm?.toString(),
    );
    return WorkoutTiles(
      ticks: true,
      controller.state == LiveDistanceState.findingGps
          ? [
              (label: LiveDistanceCopy.paceLabel, value: null),
              (label: LiveDistanceCopy.kmLabel, value: null),
              averageHr,
            ]
          : [
              controller.noPace
                  ? (label: LiveDistanceCopy.noPace, value: null)
                  : (
                      label: LiveDistanceCopy.timeLabel,
                      value: LiveDistanceCopy.clock(controller.elapsedSec),
                    ),
              averageHr,
              (
                label: LiveDistanceCopy.kcal,
                value: controller.kcal?.toString(),
              ),
            ],
    );
  }
}
