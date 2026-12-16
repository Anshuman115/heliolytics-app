// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/workouts/views/workout_summary_parts.dart';

/// The page hero: the workout's headline number, its unit, the duration on
/// the right and the chips OpenPencil hangs under it.
class WorkoutHero extends StatelessWidget {
  const WorkoutHero({
    super.key,
    required this.caption,
    required this.value,
    required this.unit,
    this.sideCaption,
    this.sideValue,
    this.huge = false,
    this.pills = const [],
  });

  final String caption;
  final String value;
  final String unit;

  /// The small `DURATION` caption on the right; null on the recovery hero.
  final String? sideCaption;
  final String? sideValue;

  /// Draws the 96 px recovery number in place of the 64 px hero number.
  final bool huge;

  final List<Widget> pills;

  static const double _numberBox = 82;
  static const double _hugeNumberBox = 122;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final box = huge ? _hugeNumberBox : _numberBox;
    final size = huge ? TdSize.fsHero : TdSize.fsDisplaySm;
    return WorkoutCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp18,
        vertical: TdSize.sp14,
      ),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: TdSize.sp10,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: TdSize.sp2,
                children: [
                  WorkoutCaption(caption),
                  SizedBox(
                    height: box,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      spacing: TdSize.sp4,
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.bottomLeft,
                            child: Text(
                              value,
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(
                                fontFamily: TdFont.fontSans,
                                fontSize: size,
                                fontWeight: TdWeight.fwBold,
                                color: colors.ink,
                                letterSpacing: huge ? -4 : -2,
                                height: box / size,
                                leadingDistribution:
                                    TextLeadingDistribution.even,
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: TdSize.sp2),
                          child: WorkoutCaption.plain(unit),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (sideValue != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: TdSize.sp1,
                children: [
                  WorkoutCaption(sideCaption ?? ''),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      sideValue!,
                      maxLines: 1,
                      softWrap: false,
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
                  ),
                ],
              ),
          ],
        ),
        if (pills.isNotEmpty)
          Wrap(spacing: TdSize.sp6, runSpacing: TdSize.sp6, children: pills),
      ],
    );
  }
}
