// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/today/controllers/your_week_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_parts.dart';
import 'package:heliolytics/app/modules/today/views/your_week_copy.dart';

/// The seven columns of step dots, one per day, with the day letters under
/// them.
///
/// One dot is [YourWeekController.stepsPerDot] steps, so a column holds at
/// most [YourWeekController.maxDots] dots. [accentIndex] draws that day's dots
/// in the accent colour, the week's busiest day.
class WeekDotColumns extends StatelessWidget {
  const WeekDotColumns({
    super.key,
    required this.counts,
    this.accentIndex = -1,
    this.skeleton = false,
  });

  /// The dots each day draws, oldest first.
  final List<int> counts;

  /// The column drawn in the accent colour; -1 draws every column in ink.
  final int accentIndex;

  /// Draws every slot as an empty well dot, the loading page's columns.
  final bool skeleton;

  /// The column block's height, dots plus the day letter.
  static const double height = 95;

  static const double _dot = TdSize.sp9;

  /// The dots' height: seven 9 px dots over 3 px gaps.
  static const double _slots =
      _dot * YourWeekController.maxDots +
      TdSize.sp3 * (YourWeekController.maxDots - 1);

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: height,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var index = 0; index < YourWeekController.weekDays; index++)
            SizedBox(
              width: TdSize.sp28,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    height: _slots,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.start,
                      spacing: TdSize.sp3,
                      children: [
                        for (
                          var dot = 0;
                          dot <
                              (skeleton
                                  ? YourWeekController.maxDots
                                  : (index < counts.length
                                        ? counts[index]
                                        : 0));
                          dot++
                        )
                          Container(
                            width: _dot,
                            height: _dot,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: skeleton
                                  ? td.well
                                  : (index == accentIndex ? td.ac : td.dg),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: TdSize.sp3),
                  Text(
                    index < YourWeekCopy.dayLetters.length
                        ? YourWeekCopy.dayLetters[index]
                        : '',
                    style: todaySans(size: TdSize.fsTiny, color: td.mut),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
