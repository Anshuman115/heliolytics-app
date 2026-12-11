// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_signal.dart';
import 'package:heliolytics/app/modules/workouts/controllers/live_modes_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/live_modes_copy.dart';

/// The three metric tiles under the cards, by mode.
class LiveModesSignals extends StatelessWidget {
  const LiveModesSignals({super.key, required this.controller});

  final LiveModesController controller;

  @override
  Widget build(BuildContext context) {
    final signals = switch (controller.state) {
      LiveModesState.runIntervals => [
        TdSignal(
          label: LiveModesCopy.thenRestLabel,
          value:
              '${LiveModesCopy.count(controller.intervalRestSec)} '
              '${LiveModesCopy.seconds}',
        ),
        TdSignal(label: LiveModesCopy.repAvg, value: _repAverage(controller)),
        TdSignal(
          label: LiveModesCopy.km,
          value: LiveModesCopy.kilometres(controller.distanceKm),
        ),
      ],
      LiveModesState.indoorCardio => [
        TdSignal(
          label: LiveModesCopy.time,
          value: LiveModesCopy.clock(controller.elapsedSec),
        ),
        TdSignal(
          label: LiveModesCopy.avgHr,
          value: LiveModesCopy.count(controller.averageBpm),
        ),
        TdSignal(
          label: LiveModesCopy.kcal,
          value: LiveModesCopy.count(controller.kcal),
        ),
      ],
      LiveModesState.strapAway => [
        const TdSignal(label: LiveModesCopy.avgHr, tone: SignalTone.missing),
        const TdSignal(label: LiveModesCopy.kcal, tone: SignalTone.missing),
        TdSignal(
          label: LiveModesCopy.steps,
          value: LiveModesCopy.stepsCount(controller.steps),
        ),
      ],
      LiveModesState.games => [
        TdSignal(
          label: LiveModesCopy.kcal,
          value: LiveModesCopy.count(controller.kcal),
        ),
        TdSignal(
          label: LiveModesCopy.peak,
          value: LiveModesCopy.count(controller.peakBpm),
        ),
        TdSignal(
          label: LiveModesCopy.hard,
          value: LiveModesCopy.count(controller.hardMinutes),
        ),
      ],
      _ => const <Widget>[],
    };
    if (signals.isEmpty) return const SizedBox.shrink();
    return Row(
      spacing: TdSize.sp8,
      children: [for (final signal in signals) Expanded(child: signal)],
    );
  }

  /// The average time one rep took, from the workout's average pace.
  static String _repAverage(LiveModesController controller) {
    final metres = controller.repDistanceM;
    final pace = controller.repAvgPaceSecPerKm;
    if (metres == null || pace == null) return LiveModesCopy.empty;
    return LiveModesCopy.clock(pace * metres ~/ 1000);
  }
}
