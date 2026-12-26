// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_charts.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_copy.dart';

/// The Load info sheet, drawn over the page with a scrim.
class WorkoutLoadInfoSheet extends StatelessWidget {
  const WorkoutLoadInfoSheet({
    super.key,
    required this.effect,
    required this.onClose,
  });

  /// This workout's training effect; null leaves the scale empty.
  final double? effect;
  final VoidCallback onClose;

  static const double _minHeight = 400;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final large = tdLargeText(context);
    final scaleStyle = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsTiny,
      fontWeight: TdWeight.fwRegular,
      color: colors.mut,
      height: 11 / TdSize.fsTiny,
    );
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: _minHeight),
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp22,
        TdSize.sp16,
        TdSize.sp22,
        TdSize.sp18,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(TdSize.rCard),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp12,
            children: [
              const SizedBox(height: 4, child: Center(child: TdGrabHandle())),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: TdSize.sp15),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        WorkoutSummaryCopy.sheetCaption,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsCaption,
                          fontWeight: TdWeight.fwMedium,
                          color: colors.mut,
                          letterSpacing: TdSize.lsCaps,
                          height: 14 / TdSize.fsCaption,
                        ),
                      ),
                    ),
                    Icon(TdIcons.info, size: TdSize.sp15, color: colors.mut),
                  ],
                ),
              ),
              Text(
                WorkoutSummaryCopy.sheetTitle,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsH2,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  letterSpacing: -0.8,
                  height: 33 / TdSize.fsH2,
                  leadingDistribution: TextLeadingDistribution.even,
                ),
              ),
              Text(
                WorkoutSummaryCopy.sheetLoadLine,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 17 / TdSize.fsLabel,
                ),
              ),
              Text(
                WorkoutSummaryCopy.sheetEffectLine,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 17 / TdSize.fsLabel,
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp4,
                children: [
                  WorkoutEffectScale(effect: effect ?? 0),
                  if (large)
                    for (final (index, label)
                        in WorkoutSummaryCopy.effectScale.indexed)
                      Text('${index + 1}  $label', style: scaleStyle)
                  else
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (final label in WorkoutSummaryCopy.effectScale)
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                label,
                                maxLines: 1,
                                style: scaleStyle,
                              ),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                spacing: TdSize.sp8,
                children: [
                  Icon(TdIcons.watch, size: TdSize.sp16, color: colors.acx),
                  Expanded(
                    child: Text(
                      WorkoutSummaryCopy.sheetNote,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsSm,
                        fontWeight: TdWeight.fwMedium,
                        color: colors.ink,
                        height: 15 / TdSize.fsSm,
                      ),
                    ),
                  ),
                ],
              ),
              TdButton(
                label: WorkoutSummaryCopy.gotIt,
                height: 44,
                radius: TdSize.rXl,
                onPressed: onClose,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
