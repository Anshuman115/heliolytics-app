// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// One buzz pattern as bars: each step's width is its duration over 22 ms,
/// on steps in the accent colour and off steps as a hollow bar.
class WindDownBuzzBars extends StatelessWidget {
  const WindDownBuzzBars({super.key, required this.steps});

  /// Alternating on and off durations, starting with an on step.
  final List<int> steps;

  static const double _height = 14;
  static const double _gap = TdSize.sp3;
  static const double _minWidth = 4;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: _gap,
      children: [
        for (var index = 0; index < steps.length; index++)
          Container(
            width: (steps[index] / 22).roundToDouble().clamp(_minWidth, 100),
            height: _height,
            decoration: BoxDecoration(
              color: index.isEven ? td.ac : td.well,
              border: index.isEven
                  ? null
                  : Border.all(color: td.line, width: 1),
              borderRadius: BorderRadius.circular(TdSize.rXs),
            ),
          ),
      ],
    );
  }
}
