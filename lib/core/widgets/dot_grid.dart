// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';

/// The day grid: 20 px dots, ten to a row. A narrow card closes the gaps
/// between the dots, so every row keeps its ten columns.
class DotGrid extends StatelessWidget {
  const DotGrid({super.key, this.count = 30, required this.dot});

  final int count;

  /// Draws the dot at an index, the oldest day first.
  final Widget Function(int index) dot;

  static const int columns = 10;
  static const double _dot = TdSize.sp20;
  static const double _width = columns * _dot + (columns - 1) * TdSize.sp8;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _width),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp8,
        children: [
          for (var start = 0; start < count; start += columns)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var index = start; index < start + columns; index++)
                  index < count
                      ? dot(index)
                      : const SizedBox.square(dimension: _dot),
              ],
            ),
        ],
      ),
    ),
  );
}
