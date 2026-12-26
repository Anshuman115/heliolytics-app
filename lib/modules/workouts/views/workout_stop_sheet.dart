// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';

/// The question a live workout asks before it ends: end it, or keep going.
///
/// It covers the live page, which keeps recording under it.
class WorkoutStopSheet extends StatelessWidget {
  const WorkoutStopSheet({
    super.key,
    required this.title,
    required this.subtitle,
    required this.endLabel,
    required this.onEnd,
    required this.onKeepGoing,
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
       endLabel = 'End workout';

  static const String keepGoing = 'Keep going';

  final String title;
  final String subtitle;
  final String endLabel;
  final VoidCallback onEnd;
  final VoidCallback onKeepGoing;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      constraints: const BoxConstraints(minHeight: 330),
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
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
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
                            fontFeatures: tdTabularFigures,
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
              const SizedBox(height: TdSize.sp4),
              TdButton(label: endLabel, icon: TdIcons.square, onPressed: onEnd),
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
    );
  }
}
