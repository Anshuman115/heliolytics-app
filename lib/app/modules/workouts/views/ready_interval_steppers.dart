// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_copy.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_stepper_card.dart';

/// The Each rep and Rest steppers of the interval frame.
class ReadyIntervalSteppers extends StatelessWidget {
  const ReadyIntervalSteppers({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    final meters = controller.intervalRepDistanceM;
    final seconds = controller.intervalRepSec;
    return ReadyStepperCard(
      rows: [
        ReadyStepRow(
          label: ReadyCopy.eachRep,
          value: meters != null
              ? '$meters m'
              : seconds != null
              ? '$seconds ${ReadyCopy.seconds}'
              : ReadyCopy.empty,
          onMinus: () => controller.stepIntervalRepDistance(-1),
          onPlus: () => controller.stepIntervalRepDistance(1),
        ),
        ReadyStepRow(
          label: ReadyCopy.rest,
          value: '${controller.intervalRestSec} ${ReadyCopy.seconds}',
          onMinus: () => controller.stepIntervalRest(-1),
          onPlus: () => controller.stepIntervalRest(1),
        ),
      ],
    );
  }
}
