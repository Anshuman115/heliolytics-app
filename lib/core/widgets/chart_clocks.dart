// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/widgets/text_width.dart';

/// The clock labels under a time chart, each at its own place on the axis.
///
/// [times] are evenly spaced, the first at the left edge and the last at the
/// right; a single time sits in the middle. The middle labels give way when
/// the row has no room for them.
class ChartClocks extends StatelessWidget {
  const ChartClocks({super.key, required this.times});

  final List<DateTime> times;

  static const double _line = 13;
  static const double _gap = TdSize.sp6;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsXs,
      fontWeight: TdWeight.fwRegular,
      height: _line / TdSize.fsXs,
      color: context.td.mut,
    );
    final labels = [for (final time in times) formatChartTime(time)];
    final widths = [
      for (final label in labels) textWidth(context, label, style),
    ];
    Widget text(int index) =>
        Text(labels[index], maxLines: 1, softWrap: false, style: style);

    return SizedBox(
      height:
          MediaQuery.textScalerOf(context).scale(TdSize.fsXs) *
          _line /
          TdSize.fsXs,
      child: switch (labels.length) {
        0 => null,
        1 => Center(child: text(0)),
        final count => LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            double left(int index) => index == 0
                ? 0
                : index == count - 1
                ? width - widths[index]
                : width * index / (count - 1) - widths[index] / 2;
            var fits = true;
            for (var index = 1; index < count; index++) {
              if (left(index) < left(index - 1) + widths[index - 1] + _gap) {
                fits = false;
              }
            }
            if (fits) {
              return Stack(
                children: [
                  for (var index = 0; index < count; index++)
                    Positioned(left: left(index), top: 0, child: text(index)),
                ],
              );
            }
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              spacing: _gap,
              children: [
                for (final index in [0, count - 1])
                  Flexible(
                    child: FittedBox(fit: BoxFit.scaleDown, child: text(index)),
                  ),
              ],
            );
          },
        ),
      },
    );
  }
}
