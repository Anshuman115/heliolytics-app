// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/activity_origin_copy.dart';
import 'package:heliolytics/app/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/activity/controllers/activity_controller.dart';
import 'package:heliolytics/app/modules/activity/views/activity_copy.dart';
import 'package:heliolytics/app/modules/activity/views/activity_header.dart';
import 'package:heliolytics/app/modules/activity/views/activity_hr_chart_card.dart';
import 'package:heliolytics/app/modules/activity/views/activity_key_stats.dart';
import 'package:heliolytics/app/modules/activity/views/activity_parts.dart';
import 'package:heliolytics/app/modules/activity/views/activity_zones_card.dart';
import 'package:heliolytics/app/modules/workouts/views/workout_summary_cards.dart';

/// The states that show a workout's heart rate: no readings, no zone dwell, no
/// key stats, or all of them.
class ActivityWorkoutContent extends StatelessWidget {
  const ActivityWorkoutContent({
    super.key,
    required this.controller,
    required this.state,
  });

  final ActivityController controller;
  final ActivityState state;

  @override
  Widget build(BuildContext context) {
    final noHr = state == ActivityState.noHr;
    final noZones = state == ActivityState.noZones;
    final noKeyStats = state == ActivityState.noKeyStats;
    final note = controller.note;
    final recoveryHours = controller.recoveryHours;
    final hrDrop = controller.hrDropBpm;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          ActivityHeader(controller: controller),
          ActivityHrHero(
            avgHr: controller.avgHrText,
            duration: controller.durationText,
            missingHr: noHr,
          ),
          if (noHr)
            _HrEmptyCard(body: controller.origin.noHrBody)
          else ...[
            ActivityHrChartCard(
              samples: controller.samples,
              minText: controller.minHrText,
              avgText: controller.avgHrText,
              maxText: controller.maxHrText,
              bounds: controller.chartBounds,
            ),
            ActivityZonesCard(
              tiles: controller.zoneTiles,
              empty: noZones
                  ? const ActivityEmptyBlock(
                      icon: TdIcons.layers,
                      title: 'No zone data',
                      body: 'Heart rate came without dwell.',
                    )
                  : null,
            ),
          ],
          if (recoveryHours != null && recoveryHours > 0)
            WorkoutRecoveryCards(hours: recoveryHours),
          if (hrDrop != null)
            WorkoutDropCard(drop: hrDrop, label: controller.hrDropLabel),
          if (noKeyStats)
            const ActivityKeysEmptyCard()
          else
            ActivityKeyStats(stats: controller.stats),
          if (noHr)
            const TdHandNote(ActivityCopy.noPulse)
          else if (noZones)
            const TdHandNote(ActivityCopy.zonesMissed)
          else if (noKeyStats)
            const TdHandNote(ActivityCopy.noExtras)
          else if (controller.isYoga)
            const TdHandNote(ActivityCopy.yoga)
          else if (note != null)
            TdHandNote(note),
        ],
      ),
    );
  }
}

class _HrEmptyCard extends StatelessWidget {
  const _HrEmptyCard({required this.body});

  final String body;

  @override
  Widget build(BuildContext context) {
    return ActivityCard(
      children: [
        const _EmptyCardHead(),
        ActivityEmptyBlock(
          icon: TdIcons.heartPulse,
          title: 'No heart-rate readings',
          body: body,
        ),
      ],
    );
  }
}

class _EmptyCardHead extends StatelessWidget {
  const _EmptyCardHead();

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: TdSize.sp8,
      children: [
        const Expanded(child: ActivityCaption('HEART RATE')),
        Text(
          'NO SAMPLES',
          maxLines: 1,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsXs,
            fontWeight: TdWeight.fwRegular,
            color: context.td.mut,
            letterSpacing: 1,
          ),
        ),
      ],
    );
  }
}
