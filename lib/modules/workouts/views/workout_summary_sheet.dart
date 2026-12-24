// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_copy.dart';

/// The Load info sheet, drawn over the page with a scrim.
class WorkoutLoadInfoSheet extends StatelessWidget {
  const WorkoutLoadInfoSheet({super.key, required this.onClose});

  final VoidCallback onClose;

  static const double _height = 400;
  static const int _scaleSegments = 5;
  static const int _filledSegments = 3;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            excludeFromSemantics: true,
            behavior: HitTestBehavior.opaque,
            onTap: onClose,
            child: ColoredBox(color: colors.ink.withValues(alpha: 0.45)),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            width: double.infinity,
            height: _height,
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp12,
              children: [
                const SizedBox(height: 4, child: Center(child: TdGrabHandle())),
                SizedBox(
                  height: TdSize.sp15,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          WorkoutSummaryCopy.sheetCaption,
                          maxLines: 1,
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
                    SizedBox(
                      height: TdSize.sp8,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: TdSize.sp3,
                        children: [
                          for (var index = 0; index < _scaleSegments; index++)
                            Expanded(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: index < _filledSegments
                                      ? colors.ac
                                      : colors.well,
                                  borderRadius: BorderRadius.circular(
                                    TdSize.rXs,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (final label in WorkoutSummaryCopy.effectScale)
                          Text(
                            label,
                            maxLines: 1,
                            style: TextStyle(
                              fontFamily: TdFont.fontSans,
                              fontSize: TdSize.fsTiny,
                              fontWeight: TdWeight.fwRegular,
                              color: colors.mut,
                              height: 11 / TdSize.fsTiny,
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
                        maxLines: 1,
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
      ],
    );
  }
}
