import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/modules/workouts/controllers/workout_summary_controller.dart';
import 'package:heliolytics/modules/workouts/views/workout_hr_line.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_copy.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_parts.dart';

/// The workout's heart rate: the line over its baseline and the min, average
/// and max under it. Absent when the workout has no heart rate at all.
class WorkoutHrCard extends StatelessWidget {
  const WorkoutHrCard({super.key, required this.controller});

  final WorkoutSummaryController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final line = workoutHrLine(controller);
      final labels = [
        (WorkoutSummaryCopy.chartMin, controller.minHr),
        (WorkoutSummaryCopy.chartAvg, controller.avgHr),
        (WorkoutSummaryCopy.chartMax, controller.maxHr),
      ];
      if (line == null && labels.every((label) => label.$2 == null)) {
        return const SizedBox.shrink();
      }
      return WorkoutCard(
        gap: TdSize.sp6,
        children: [
          const WorkoutCardHead(caption: WorkoutSummaryCopy.heartRate),
          ?line,
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: TdSize.sp8,
            children: [
              for (final (caption, bpm) in labels)
                if (bpm != null)
                  WorkoutTinyCaps(WorkoutSummaryCopy.chartLabel(caption, bpm)),
            ],
          ),
        ],
      );
    });
  }
}

/// The open workout's heart rate line, or null while there is no reading.
/// Read it inside an [Obx]: the readings arrive after the workout.
Widget? workoutHrLine(WorkoutSummaryController controller) {
  final samples = controller.samples.toList();
  final start = controller.startedAt;
  final end = controller.endedAt;
  if (samples.isEmpty || start == null || end == null) return null;
  return WorkoutHrLine(
    samples: samples,
    start: start,
    end: end,
    maxGap: controller.maxSampleGap,
    pauses: controller.pauses,
    low: controller.minHr,
    high: controller.maxHr,
  );
}
