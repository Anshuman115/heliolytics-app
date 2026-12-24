// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/widgets/components/td_button.dart';
import 'package:heliolytics/core/widgets/components/td_grab_handle.dart';
import 'package:heliolytics/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';

/// The question a live workout asks before it ends: end it, or keep going.
///
/// It covers the live page, which keeps recording under it. A tap on the
/// scrim keeps going.
class WorkoutStopSheet extends StatelessWidget {
  const WorkoutStopSheet({
    super.key,
    required this.title,
    required this.subtitle,
    required this.endLabel,
    required this.onEnd,
    required this.onKeepGoing,
    this.note,
  });

  /// The question after a tap on Stop.
  WorkoutStopSheet.end({
    super.key,
    required String sportName,
    required int elapsedSec,
    required bool paused,
    required this.onEnd,
    required this.onKeepGoing,
  }) : title = 'End ${sportName.toLowerCase()}?',
       subtitle =
           '${formatClockDuration(elapsedSec)} so far, '
           '${paused ? 'paused' : 'still recording'}',
       endLabel = 'End workout',
       note = null;

  static const String keepGoing = 'Keep going';

  final String title;
  final String subtitle;
  final String endLabel;
  final String? note;
  final VoidCallback onEnd;
  final VoidCallback onKeepGoing;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final note = this.note;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            onTap: onKeepGoing,
            child: ColoredBox(color: colors.ink.withValues(alpha: 0.45)),
          ),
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
                            title,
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
                          Text(
                            subtitle,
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
                const SizedBox(height: TdSize.sp4),
                TdButton(
                  label: endLabel,
                  icon: TdIcons.square,
                  onPressed: onEnd,
                ),
                TdButton(
                  label: keepGoing,
                  icon: TdIcons.play,
                  kind: ButtonKind.secondary,
                  onPressed: onKeepGoing,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
