// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_signal.dart';
import 'package:heliolytics/app/modules/workouts/controllers/live_distance_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/live_distance_copy.dart';

/// The three metric tiles under the hero: time, average heart rate and
/// calories, or the two missing pace tiles while the phone finds a fix.
class LiveDistanceSignals extends StatelessWidget {
  const LiveDistanceSignals({super.key, required this.controller});

  final LiveDistanceController controller;

  @override
  Widget build(BuildContext context) {
    final finding = controller.state == LiveDistanceState.findingGps;
    final signals = finding
        ? [
            const TdSignal(
              label: LiveDistanceCopy.paceLabel,
              tone: SignalTone.missing,
            ),
            const TdSignal(
              label: LiveDistanceCopy.kmLabel,
              tone: SignalTone.missing,
            ),
            TdSignal(
              label: LiveDistanceCopy.avgHr,
              value: _value(controller.averageBpm),
            ),
          ]
        : [
            TdSignal(
              label: LiveDistanceCopy.timeLabel,
              value: LiveDistanceCopy.clock(controller.elapsedSec),
            ),
            TdSignal(
              label: LiveDistanceCopy.avgHr,
              value: _value(controller.averageBpm),
            ),
            TdSignal(
              label: LiveDistanceCopy.kcal,
              value: _value(controller.kcal),
            ),
          ];
    return Row(
      spacing: TdSize.sp8,
      children: [for (final signal in signals) Expanded(child: signal)],
    );
  }

  static String _value(int? value) =>
      value == null ? LiveDistanceCopy.empty : '$value';
}
