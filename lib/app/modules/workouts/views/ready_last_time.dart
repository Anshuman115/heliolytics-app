// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_copy.dart';

/// The LAST TIME caption and up to three figure tiles.
class ReadyLastTime extends StatelessWidget {
  const ReadyLastTime({
    super.key,
    required this.controller,
    this.fullDate = false,
  });

  final ReadyController controller;
  final bool fullDate;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final figures = controller.lastTimeFigures;
    if (figures.isEmpty) return const SizedBox.shrink();
    final startedAt = controller.lastStartedAt;
    final weekday = startedAt == null
        ? null
        : fullDate
        ? ReadyCopy.dateLabel(startedAt)
        : ReadyCopy.weekday(startedAt);
    final rows = [
      for (var index = 0; index < figures.length; index += 3)
        figures.sublist(index, (index + 3).clamp(0, figures.length)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        SizedBox(
          height: 14,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                ReadyCopy.lastTime,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  letterSpacing: TdSize.lsCaps,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              if (weekday != null)
                Padding(
                  padding: const EdgeInsets.only(right: TdSize.sp4),
                  child: Text(
                    weekday,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsCaption,
                      fontWeight: TdWeight.fwMedium,
                      color: colors.mut,
                      height: 14 / TdSize.fsCaption,
                    ),
                  ),
                ),
            ],
          ),
        ),
        for (final row in rows)
          SizedBox(
            height: 57,
            child: Row(
              spacing: TdSize.sp8,
              children: [
                for (final figure in row)
                  Expanded(
                    child: _Figure(figure: figure, controller: controller),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.figure, required this.controller});

  final LastTimeFigure figure;
  final ReadyController controller;

  @override
  Widget build(BuildContext context) {
    final value = ReadyCopy.figValue(figure, controller);
    return TdSignal(
      label: ReadyCopy.figureLabel(figure),
      value: value,
      tone: value == null ? SignalTone.missing : SignalTone.normal,
    );
  }
}
