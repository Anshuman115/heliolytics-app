// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_signal.dart';
import 'package:heliolytics/modules/workouts/controllers/live_modes_controller.dart';
import 'package:heliolytics/modules/workouts/views/live_modes_copy.dart';

/// The three metric tiles under the heart rate card.
class LiveModesSignals extends StatelessWidget {
  const LiveModesSignals({super.key, required this.controller});

  final LiveModesController controller;

  @override
  Widget build(BuildContext context) {
    final signals = switch (controller.state) {
      LiveModesState.strapAway => [
        const TdSignal(label: LiveModesCopy.avgHr, tone: SignalTone.missing),
        const TdSignal(label: LiveModesCopy.kcal, tone: SignalTone.missing),
        TdSignal(
          label: LiveModesCopy.steps,
          value: LiveModesCopy.stepsCount(controller.steps),
        ),
      ],
      LiveModesState.free => [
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
    };
    return Row(
      spacing: TdSize.sp8,
      children: [for (final signal in signals) Expanded(child: signal)],
    );
  }
}
