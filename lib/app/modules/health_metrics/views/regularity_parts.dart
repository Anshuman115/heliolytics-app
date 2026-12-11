// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_dot.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/regularity_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/regularity_copy.dart';

/// The bed-and-wake card: seven nights on the clock, the usual bedtime and
/// wake bands, and the two usual times under the axis.
class RegularityChartCard extends StatelessWidget {
  const RegularityChartCard({
    super.key,
    required this.controller,
    this.learning = false,
  });

  final RegularityController controller;

  /// True while the night count is short: the usual times give way to the
  /// nights still needed.
  final bool learning;

  static const double _labelWidth = TdSize.sp16;
  static const double _labelGap = TdSize.sp12;
  static const double _rowHeight = 19;
  static const double _chartHeight = 133;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final bars = controller.bars;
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                RegularityCopy.chartCaption,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: td.mut,
                  letterSpacing: TdSize.lsCaps,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              const Spacer(),
              _LegendKey(color: td.well, label: RegularityCopy.legendUsual),
              const SizedBox(width: TdSize.sp10),
              const _LegendKey(
                kind: DotKind.good,
                label: RegularityCopy.legendAsleep,
              ),
            ],
          ),
          SizedBox(
            height: _chartHeight,
            child: Row(
              children: [
                SizedBox(
                  width: _labelWidth,
                  child: Column(
                    children: [
                      for (final bar in bars)
                        SizedBox(
                          height: _rowHeight,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              RegularityCopy.weekdayInitial(bar.weekday),
                              style: TextStyle(
                                fontFamily: TdFont.fontSans,
                                fontSize: TdSize.fsXs,
                                fontWeight: TdWeight.fwSemibold,
                                color: bar.isLatest ? td.ink : td.mut,
                                height: 13 / TdSize.fsXs,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: _labelGap),
                Expanded(
                  child: CustomPaint(
                    size: const Size(0, _chartHeight),
                    painter: _NightChartPainter(
                      bars: bars,
                      usualFrom: controller.usualOnsetMinute,
                      usualTo: controller.usualWakeMinute,
                      latestColor: td.ink,
                      nightColor: td.df,
                      usualColor: td.well,
                      emptyColor: td.line,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: _labelWidth + _labelGap),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final hour in RegularityCopy.axisHours)
                  Text(
                    hour,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsXs,
                      fontWeight: TdWeight.fwSemibold,
                      color: td.mut,
                      height: 13 / TdSize.fsXs,
                    ),
                  ),
              ],
            ),
          ),
          if (learning)
            Row(
              spacing: TdSize.sp6,
              children: [
                Icon(TdIcons.moon, size: TdSize.fsTitleSm, color: td.acx),
                Text(
                  RegularityCopy.needsNights(controller.minNights),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsLabel,
                    fontWeight: TdWeight.fwRegular,
                    color: td.mut,
                    height: 17 / TdSize.fsLabel,
                  ),
                ),
              ],
            )
          else if (controller.usualOnset != null ||
              controller.usualWake != null)
            Row(
              spacing: TdSize.sp16,
              children: [
                if (controller.usualOnset != null)
                  _UsualTime(
                    icon: TdIcons.moon,
                    label: RegularityCopy.asleepBy(controller.usualOnset!),
                  ),
                if (controller.usualWake != null)
                  _UsualTime(
                    icon: TdIcons.sun,
                    label: RegularityCopy.upAt(controller.usualWake!),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// One key in the card's head: a 10 px dot of the same shape as the drawing.
class _LegendKey extends StatelessWidget {
  const _LegendKey({this.kind, this.color, required this.label});

  final DotKind? kind;

  /// The key's fill for a shape the 20 px dots do not have; used when [kind]
  /// is null.
  final Color? color;

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: TdSize.sp5,
      children: [
        if (kind != null)
          TdDot(kind: kind!, size: TdSize.sp10)
        else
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
            height: 15 / TdSize.fsSm,
          ),
        ),
      ],
    );
  }
}

/// The moon or sun and its usual time under the axis.
class _UsualTime extends StatelessWidget {
  const _UsualTime({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Row(
      spacing: TdSize.sp6,
      children: [
        Icon(icon, size: TdSize.fsTitleSm, color: td.acx),
        Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsLabel,
            fontWeight: TdWeight.fwRegular,
            color: td.mut,
            height: 17 / TdSize.fsLabel,
          ),
        ),
      ],
    );
  }
}

/// Draws the night rows over the axis: the usual bedtime and wake as full
/// height bands, each night's sleep as a bar, and a thin line for a night with
/// no sleep.
class _NightChartPainter extends CustomPainter {
  const _NightChartPainter({
    required this.bars,
    required this.usualFrom,
    required this.usualTo,
    required this.latestColor,
    required this.nightColor,
    required this.usualColor,
    required this.emptyColor,
  });

  final List<RegularityBar> bars;
  final int? usualFrom;
  final int? usualTo;
  final Color latestColor;
  final Color nightColor;
  final Color usualColor;
  final Color emptyColor;

  static const double _barHeight = 13;
  static const double _rowHeight = 19;
  static const double _usualFromWidth = TdSize.sp11;
  static const double _usualToWidth = TdSize.sp10;

  @override
  void paint(Canvas canvas, Size size) {
    final from = usualFrom;
    final to = usualTo;
    if (from != null) {
      final x = _x(from, size.width);
      canvas.drawRect(
        Rect.fromLTWH(x - _usualFromWidth / 2, 0, _usualFromWidth, size.height),
        Paint()..color = usualColor,
      );
    }
    if (to != null) {
      final x = _x(to, size.width);
      canvas.drawRect(
        Rect.fromLTWH(x - _usualToWidth / 2, 0, _usualToWidth, size.height),
        Paint()..color = usualColor,
      );
    }
    for (var row = 0; row < bars.length; row++) {
      final bar = bars[row];
      final y = row * _rowHeight;
      if (!bar.hasSleep) {
        if (from == null || to == null) continue;
        final start = _x(from, size.width);
        final end = _x(to, size.width);
        canvas.drawRect(
          Rect.fromLTWH(start, y + (_rowHeight - 2) / 2, end - start, 2),
          Paint()..color = emptyColor,
        );
        continue;
      }
      final start = _x(bar.fromMinute!, size.width);
      final end = _x(bar.toMinute!, size.width);
      canvas.drawRect(
        Rect.fromLTWH(
          start,
          y + (_rowHeight - _barHeight) / 2,
          end - start,
          _barHeight,
        ),
        Paint()..color = bar.isLatest ? latestColor : nightColor,
      );
    }
  }

  /// A minute offset from the axis start as an x on the lane.
  double _x(int minute, double width) {
    final clamped = minute.clamp(0, RegularityController.axisLengthMinutes);
    return clamped / RegularityController.axisLengthMinutes * width;
  }

  @override
  bool shouldRepaint(_NightChartPainter old) =>
      old.bars != bars ||
      old.usualFrom != usualFrom ||
      old.usualTo != usualTo ||
      old.latestColor != latestColor ||
      old.nightColor != nightColor ||
      old.usualColor != usualColor ||
      old.emptyColor != emptyColor;
}
