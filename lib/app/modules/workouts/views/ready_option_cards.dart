// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_copy.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_stepper_card.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_switches.dart';

/// The strength plan options: rest, set counting and the rep card.
class ReadyStrengthOptions extends StatelessWidget {
  const ReadyStrengthOptions({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    final setup = controller.setup.value;
    return ReadyStepperCard(
      rows: [
        ReadyStepRow(
          label: ReadyCopy.restBetweenSets,
          value: '${controller.strengthRestSec} ${ReadyCopy.seconds}',
          onMinus: () => controller.stepStrengthRest(-1),
          onPlus: () => controller.stepStrengthRest(1),
        ),
        ReadySwitchRow(
          icon: TdIcons.listChecks,
          label: ReadyCopy.trackSets,
          sub: ReadyCopy.trackSetsSub,
          value: setup.trackSets,
          onChanged: controller.toggleTrackSets,
        ),
        ReadySwitchRow(
          icon: TdIcons.notebookPen,
          label: ReadyCopy.logReps,
          sub: ReadyCopy.logRepsSub,
          value: setup.logReps,
          onChanged: controller.toggleLogReps,
        ),
        ReadySwitchRow(
          icon: TdIcons.heart,
          label: ReadyCopy.endRestEarly,
          sub: ReadyCopy.endRestEarlySub,
          value: setup.endRestEarly,
          onChanged: controller.toggleEndRestEarly,
        ),
      ],
    );
  }
}

/// The timed HIIT options: work, rest and the warm up.
class ReadyHiitTimedOptions extends StatelessWidget {
  const ReadyHiitTimedOptions({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    return ReadyStepperCard(
      rows: [
        ReadyStepRow(
          label: ReadyCopy.work,
          value: '${controller.hiitWorkSec} ${ReadyCopy.seconds}',
          onMinus: () => controller.stepHiitWork(-1),
          onPlus: () => controller.stepHiitWork(1),
        ),
        ReadyStepRow(
          label: ReadyCopy.rest,
          value: '${controller.hiitRestSec} ${ReadyCopy.seconds}',
          onMinus: () => controller.stepHiitRest(-1),
          onPlus: () => controller.stepHiitRest(1),
        ),
        ReadySwitchRow(
          icon: TdIcons.flame,
          label: ReadyCopy.warmUp,
          sub: ReadyCopy.warmUpSub,
          value: controller.setup.value.warmUp,
          onChanged: controller.toggleWarmUp,
        ),
      ],
    );
  }
}

/// The every-minute HIIT options: the round clock and the warm up.
class ReadyHiitEveryMinuteOptions extends StatelessWidget {
  const ReadyHiitEveryMinuteOptions({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    return ReadyStepperCard(
      rows: [
        ReadyStepRow(
          label: ReadyCopy.roundEvery,
          value: formatClockDuration(controller.hiitRoundEverySec),
          onMinus: () => controller.stepRoundEvery(-1),
          onPlus: () => controller.stepRoundEvery(1),
        ),
        ReadySwitchRow(
          icon: TdIcons.flame,
          label: ReadyCopy.warmUp,
          sub: ReadyCopy.warmUpSub,
          value: controller.setup.value.warmUp,
          onChanged: controller.toggleWarmUp,
        ),
      ],
    );
  }
}

/// The game period and break steppers.
class ReadyGameSteppers extends StatelessWidget {
  const ReadyGameSteppers({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    final split = controller.setup.value.gameSplit ?? PeriodSplit.halves;
    final label = switch (split) {
      PeriodSplit.halves => ReadyCopy.eachHalf,
      PeriodSplit.quarters => ReadyCopy.eachQuarter,
      PeriodSplit.periods => ReadyCopy.eachPeriod,
    };
    return ReadyStepperCard(
      rows: [
        ReadyStepRow(
          label: label,
          value: '${controller.gamePeriodMin} ${ReadyCopy.min}',
          onMinus: () => controller.stepGamePeriod(-1),
          onPlus: () => controller.stepGamePeriod(1),
        ),
        ReadyStepRow(
          label: ReadyCopy.breakTime,
          value: '${controller.gameBreakMin} ${ReadyCopy.min}',
          onMinus: () => controller.stepGameBreak(-1),
          onPlus: () => controller.stepGameBreak(1),
        ),
      ],
    );
  }
}

/// The mind and body card: one Quiet strap switch.
class ReadyMindSwitch extends StatelessWidget {
  const ReadyMindSwitch({super.key, required this.controller});

  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    return ReadyStepperCard(
      rows: [
        ReadySwitchRow(
          icon: TdIcons.bellOff,
          label: ReadyCopy.quietStrap,
          sub: ReadyCopy.quietStrapSub,
          value: controller.setup.value.quietStrap,
          onChanged: controller.toggleQuietStrap,
        ),
      ],
    );
  }
}
