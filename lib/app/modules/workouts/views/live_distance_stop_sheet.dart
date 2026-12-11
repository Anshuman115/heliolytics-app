// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_button.dart';
import 'package:heliolytics/app/core/widgets/components/td_grab_handle.dart';
import 'package:heliolytics/app/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/workouts/controllers/live_distance_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/live_distance_copy.dart';

/// The auto-pause sheet: the scrim, the still time and the two ways out.
class LiveDistanceStopSheet extends StatelessWidget {
  const LiveDistanceStopSheet({super.key, required this.controller});

  final LiveDistanceController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final stillSince = controller.stillSince;
    final note = controller.note;
    return Stack(
      children: [
        Positioned.fill(
          child: ColoredBox(color: colors.ink.withValues(alpha: 0.45)),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            height: 330,
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(
              TdSize.sp20,
              TdSize.sp10,
              TdSize.sp20,
              TdSize.sp22,
            ),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(TdSize.rCard),
                bottom: Radius.circular(TdSize.rScreen),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp12,
              children: [
                const SizedBox(height: 5, child: Center(child: TdGrabHandle())),
                Row(
                  spacing: TdSize.sp14,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: colors.ac,
                        borderRadius: BorderRadius.circular(TdSize.rTile),
                      ),
                      child: Icon(TdIcons.hand, size: 20, color: colors.onac),
                    ),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: TdSize.sp2,
                        children: [
                          Text(
                            LiveDistanceCopy.looksLikeYouStopped,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: TdFont.fontSans,
                              fontSize: TdSize.fsValue,
                              fontWeight: TdWeight.fwBold,
                              color: colors.ink,
                              height: 24 / TdSize.fsValue,
                            ),
                          ),
                          if (stillSince != null)
                            Text(
                              LiveDistanceCopy.stillSinceText(stillSince),
                              style: TextStyle(
                                fontFamily: TdFont.fontSans,
                                fontSize: TdSize.fsLabel,
                                fontWeight: TdWeight.fwRegular,
                                color: colors.mut,
                                height: 17 / TdSize.fsLabel,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (note != null)
                  TdHandNote(note, size: TdHandNoteSize.compact),
                const SizedBox(height: 4),
                TdButton(
                  label: stillSince == null
                      ? LiveDistanceCopy.holdToEnd
                      : LiveDistanceCopy.endAtButton(stillSince),
                  icon: TdIcons.square,
                  onPressed: stillSince == null ? null : controller.endAtStill,
                ),
                TdButton(
                  label: LiveDistanceCopy.keepGoing,
                  icon: TdIcons.play,
                  kind: ButtonKind.secondary,
                  onPressed: controller.keepGoing,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
