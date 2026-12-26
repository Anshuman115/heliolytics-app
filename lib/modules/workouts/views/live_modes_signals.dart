import 'package:flutter/widgets.dart';

import 'package:heliolytics/modules/workouts/controllers/live_modes_controller.dart';
import 'package:heliolytics/modules/workouts/views/live_modes_copy.dart';
import 'package:heliolytics/modules/workouts/views/workout_tiles.dart';

/// The three metric tiles under the heart rate card.
class LiveModesSignals extends StatelessWidget {
  const LiveModesSignals({super.key, required this.controller});

  final LiveModesController controller;

  @override
  Widget build(BuildContext context) => WorkoutTiles(
    ticks: true,
    switch (controller.state) {
      LiveModesState.strapAway => [
        (label: LiveModesCopy.avgHr, value: null),
        (label: LiveModesCopy.kcal, value: null),
        (
          label: LiveModesCopy.steps,
          value: LiveModesCopy.stepsCount(controller.steps),
        ),
      ],
      LiveModesState.free => [
        (
          label: LiveModesCopy.kcal,
          value: LiveModesCopy.count(controller.kcal),
        ),
        (
          label: LiveModesCopy.peak,
          value: LiveModesCopy.count(controller.peakBpm),
        ),
        (
          label: LiveModesCopy.hard,
          value: LiveModesCopy.count(controller.hardMinutes),
        ),
      ],
    },
  );
}
