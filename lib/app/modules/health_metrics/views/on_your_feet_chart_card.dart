// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/on_your_feet_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';

/// The hour stack card: the legend, the 24 stacked columns, the hour axis and
/// the strip note under the chart.
class OnYourFeetChartCard extends StatelessWidget {
  const OnYourFeetChartCard({
    super.key,
    required this.controller,
    this.loading = false,
  });

  final OnYourFeetController controller;

  /// Draws the placeholder bars and no legend, as OpenPencil's loading frame does.
  final bool loading;

  /// The chart's height in OpenPencil.
  static const double chartHeight = 96;

  /// The height of a full hour of recorded minutes in OpenPencil.
  static const double fullHourHeight = 84;

  /// The 3 px track OpenPencil keeps for an hour with no classified minute.
  static const double emptyHourHeight = 3;

  static const double _barGap = TdSize.sp2;

  /// OpenPencil's loading bars: the loaded frame's shape, drawn in the track colour.
  static const List<List<int>> _placeholderHours = [
    [0, 0, 0, 0],
    [0, 0, 0, 0],
    [0, 0, 0, 0],
    [0, 0, 0, 0],
    [0, 0, 0, 0],
    [0, 0, 0, 0],
    [0, 6, 6, 4],
    [7, 10, 22, 16],
    [0, 14, 30, 15],
    [0, 6, 36, 16],
    [0, 4, 38, 16],
    [0, 8, 32, 18],
    [0, 16, 32, 10],
    [0, 10, 34, 14],
    [0, 0, 0, 60],
    [0, 0, 0, 60],
    [0, 10, 40, 15],
    [5, 18, 22, 12],
    [0, 12, 28, 18],
    [0, 8, 32, 18],
    [0, 6, 26, 26],
    [0, 4, 22, 30],
    [0, 2, 20, 34],
    [0, 0, 0, 0],
  ];

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final hours = loading
        ? _placeholderHours
        : [
            for (final row in controller.postureHours)
              [row.runMin, row.walkMin, row.standMin, row.sitMin],
          ];
    final strip = loading ? null : _stripText();
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          loading ? _caption(context) : _head(context),
          SizedBox(
            height: chartHeight,
            child: Row(
              spacing: TdSize.sp3,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final minutes in hours)
                  Expanded(
                    child: _stack(context, minutes, loading ? td.line : null),
                  ),
              ],
            ),
          ),
          _axis(context),
          if (strip != null) _stripNote(context, strip),
        ],
      ),
    );
  }

  Widget _caption(BuildContext context) {
    return Text(
      HealthMetricsCopy.byTheHour,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsCaption,
        fontWeight: TdWeight.fwMedium,
        color: context.td.mut,
        letterSpacing: TdSize.lsCaps,
      ),
    );
  }

  Widget _head(BuildContext context) {
    final td = context.td;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _caption(context),
        Row(
          spacing: TdSize.sp8,
          children: [
            _key(context, OnYourFeetCopy.legendRun, td.ac),
            _key(context, OnYourFeetCopy.legendWalk, td.dg),
            _key(context, OnYourFeetCopy.legendStand, td.df),
            _key(context, OnYourFeetCopy.legendSit, td.dl),
          ],
        ),
      ],
    );
  }

  Widget _key(BuildContext context, String label, Color color) {
    return Row(
      spacing: TdSize.sp5,
      children: [
        Container(
          width: TdSize.sp10,
          height: TdSize.sp10,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsSm,
            fontWeight: TdWeight.fwRegular,
            color: context.td.mut,
          ),
        ),
      ],
    );
  }

  /// One hour's column, drawn from the bottom up as sit, stand, walk, run.
  Widget _stack(BuildContext context, List<int> minutes, Color? override) {
    final td = context.td;
    final total = minutes.fold<int>(0, (sum, value) => sum + value);
    if (total == 0) {
      return Align(
        alignment: Alignment.bottomCenter,
        child: Container(
          height: emptyHourHeight,
          decoration: BoxDecoration(
            color: override ?? td.line,
            borderRadius: BorderRadius.circular(TdSize.rBar),
          ),
        ),
      );
    }
    final parts = [
      for (var index = 0; index < minutes.length; index++)
        if (minutes[index] > 0) (minutes[index], index),
    ];
    final gaps = _barGap * (parts.length - 1);
    final scale = math.min(
      fullHourHeight / OnYourFeetController.chartFullMinutes,
      (chartHeight - gaps) / total,
    );
    final colors = [td.ac, td.dg, td.df, td.dl];
    return Align(
      alignment: Alignment.bottomCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.end,
        spacing: _barGap,
        children: [
          for (final part in parts)
            Container(
              height: part.$1 * scale,
              decoration: BoxDecoration(
                color: override ?? colors[part.$2],
                borderRadius: BorderRadius.circular(TdSize.rBar),
              ),
            ),
        ],
      ),
    );
  }

  Widget _axis(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        for (final hour in HealthMetricsCopy.axisHours)
          Text(
            hour,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsXs,
              fontWeight: TdWeight.fwRegular,
              color: context.td.mut,
            ),
          ),
      ],
    );
  }

  Widget _stripNote(BuildContext context, String text) {
    return Text(
      text,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsLabel,
        fontWeight: TdWeight.fwRegular,
        color: context.td.mut,
      ),
    );
  }

  /// The off-wrist stretch while the strap was off, otherwise the longest sit.
  String? _stripText() {
    if (controller.pageState == OnYourFeetPageState.strapOff) {
      final gaps = controller.offWristGaps;
      if (gaps.isNotEmpty) {
        final gap = gaps.first;
        return OnYourFeetCopy.offWrist(
          _clock(gap.startMinute),
          _clock(gap.endMinute),
        );
      }
    }
    final minutes = controller.longestSitMin;
    final clock = controller.longestSitClock;
    if (minutes == null || clock == null) return null;
    return OnYourFeetCopy.longestSit(OnYourFeetCopy.duration(minutes), clock);
  }

  static String _clock(int minuteOfDay) {
    final hour = (minuteOfDay ~/ 60).toString().padLeft(2, '0');
    final minute = (minuteOfDay % 60).toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
