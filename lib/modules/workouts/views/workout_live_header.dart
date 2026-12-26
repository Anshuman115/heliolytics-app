// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_copy.dart';
import 'package:heliolytics/modules/workouts/views/workout_ends_row.dart';

/// The top row of every live workout: minimise, the sport over its status
/// line, and the state chip.
class WorkoutLiveHeader extends StatelessWidget {
  const WorkoutLiveHeader({
    super.key,
    required this.sportName,
    required this.status,
    required this.chip,
    required this.chipTone,
  });

  final String sportName;
  final String status;
  final String chip;
  final PillTone chipTone;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final large = tdLargeText(context);
    final names = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp1,
      children: [
        Text(
          sportName,
          maxLines: large ? null : 1,
          overflow: large ? null : TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsTitle,
            fontWeight: TdWeight.fwBold,
            color: colors.ink,
            height: 22 / TdSize.fsTitle,
          ),
        ),
        Text(
          status,
          maxLines: large ? null : 1,
          overflow: large ? null : TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsCaption,
            fontWeight: TdWeight.fwRegular,
            color: colors.mut,
            height: 14 / TdSize.fsCaption,
          ),
        ),
      ],
    );
    final title = Row(
      mainAxisSize: large ? MainAxisSize.min : MainAxisSize.max,
      spacing: TdSize.sp10,
      children: [
        TdIconButton(
          icon: TdIcons.chevronDown,
          label: LiveDistanceCopy.minimise,
          onPressed: Get.back<void>,
        ),
        if (large) Flexible(child: names) else Expanded(child: names),
      ],
    );
    final pill = TdPill(
      label: chip,
      tone: chipTone,
      dotColor: switch (chipTone) {
        PillTone.accent => colors.onac,
        PillTone.ink => colors.card,
        PillTone.well => colors.mut,
      },
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp2,
        TdSize.sp4,
        TdSize.sp2,
        TdSize.sp2,
      ),
      child: large
          ? WorkoutEndsRow(start: title, end: pill)
          : Row(
              spacing: TdSize.sp10,
              children: [Expanded(child: title), pill],
            ),
    );
  }
}
