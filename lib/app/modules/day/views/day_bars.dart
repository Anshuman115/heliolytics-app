// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// The Pen's bar chart: a row of bars whose heights map the load range onto
/// the 10 to 40 px band. A missing load draws the shortest bar; the last bar
/// takes the accent.
class DayBars extends StatelessWidget {
  const DayBars({super.key, required this.values, required this.barWidth});

  final List<double?> values;
  final double barWidth;

  static const double _minHeight = TdSize.sp10;
  static const double _maxHeight = TdSize.sp40;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final maxLoad = values.whereType<double>().fold<double?>(
      null,
      (max, value) => max == null || value > max ? value : max,
    );
    return SizedBox(
      height: _maxHeight,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Container(
              width: barWidth,
              height: _height(values[i], maxLoad),
              decoration: BoxDecoration(
                color: i == values.length - 1 ? colors.ac : colors.dl,
                borderRadius: BorderRadius.circular(TdSize.rBarLg),
              ),
            ),
        ],
      ),
    );
  }

  static double _height(double? load, double? maxLoad) {
    if (load == null || maxLoad == null || maxLoad <= 0) return _minHeight;
    return _minHeight + (_maxHeight - _minHeight) * (load / maxLoad);
  }
}
