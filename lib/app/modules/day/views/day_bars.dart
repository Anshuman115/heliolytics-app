// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// The OpenPencil's bar chart: a row of bars whose heights map the load range onto
/// the [minHeight] to [maxHeight] band inside a [chartHeight] slot. A missing
/// load draws the shortest bar; the last bar takes the accent.
class DayBars extends StatelessWidget {
  const DayBars({
    super.key,
    required this.values,
    required this.barWidth,
    this.chartHeight = TdSize.sp40,
    this.minHeight = TdSize.sp10,
    this.maxHeight = TdSize.sp40,
    this.barColor,
  });

  final List<double?> values;
  final double barWidth;

  /// The chart slot the bars sit at the bottom of.
  final double chartHeight;

  /// The shortest bar; the OpenPencil lifts the weekly chart's floor.
  final double minHeight;

  /// The tallest bar.
  final double maxHeight;

  /// The bar fill; null uses `dl`. The weekly chart uses `dim`.
  final Color? barColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final maxLoad = values.whereType<double>().fold<double?>(
      null,
      (max, value) => max == null || value > max ? value : max,
    );
    return SizedBox(
      height: chartHeight,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Container(
              width: barWidth,
              height: _height(values[i], maxLoad),
              decoration: BoxDecoration(
                color: i == values.length - 1
                    ? colors.ac
                    : (barColor ?? colors.dl),
                borderRadius: BorderRadius.circular(TdSize.rBarLg),
              ),
            ),
        ],
      ),
    );
  }

  double _height(double? load, double? maxLoad) {
    if (load == null || maxLoad == null || maxLoad <= 0) return minHeight;
    return minHeight + (maxHeight - minHeight) * (load / maxLoad);
  }
}
