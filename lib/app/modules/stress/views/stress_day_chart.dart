// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/stress/controllers/stress_controller.dart';
import 'package:heliolytics/app/modules/stress/views/stress_copy.dart';

/// The TODAY block: the half-hour chart with its sleep shade, or the note that
/// the chart needs a second reading.
class StressDayChart extends StatelessWidget {
  const StressDayChart({
    super.key,
    required this.controller,
    required this.state,
  });

  final StressController controller;
  final StressPageState state;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final oneSample = state == StressPageState.oneSample;
    final note = oneSample
        ? null
        : StressCopy.dayNote(state, controller.latestZone);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp14,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: oneSample ? TdSize.sp8 : TdSize.sp6,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                StressCopy.today,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  letterSpacing: TdSize.lsCaps,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              if (note != null)
                Text(
                  note,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  style: TextStyle(
                    fontFamily: TdFont.fontHand,
                    fontSize: TdSize.fsValueLg,
                    fontWeight: TdWeight.fwSemibold,
                    color: colors.acx,
                    height: 26 / TdSize.fsValueLg,
                  ),
                ),
            ],
          ),
          if (oneSample)
            const _HiddenChart()
          else ...[
            _DayChart(values: controller.halfHours, sleep: controller.sleep),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final label in StressCopy.hourAxis)
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsTiny,
                      fontWeight: TdWeight.fwRegular,
                      color: colors.dim,
                      height: 11 / TdSize.fsTiny,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _HiddenChart extends StatelessWidget {
  const _HiddenChart();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      height: 92,
      decoration: BoxDecoration(
        border: Border.all(color: colors.df, width: 1),
        borderRadius: BorderRadius.circular(TdSize.rLg),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: TdSize.sp8,
        children: [
          Icon(TdIcons.activity, size: 16, color: colors.dim),
          Text(
            StressCopy.chartNeedsTwo,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 17 / TdSize.fsLabel,
            ),
          ),
        ],
      ),
    );
  }
}

class _DayChart extends StatelessWidget {
  const _DayChart({required this.values, required this.sleep});

  final List<StressHourPoint> values;
  final SleepSession? sleep;

  static const double _height = 92;

  /// Pen draws the bars 4 px above the well's floor and keeps 3 px clear at
  /// the top, so 0 to 100 fills the 85 px in between.
  static const double _barArea = 85;
  static const double _floor = 4;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final accentIndex = _lastIndex(values);
    return SizedBox(
      height: _height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(TdSize.rLg),
        child: ColoredBox(
          color: colors.well,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return Stack(
                children: [
                  for (final (from, to) in _shadeSpans(sleep))
                    Positioned(
                      left: width * from / 1440,
                      width: width * (to - from) / 1440,
                      top: 0,
                      bottom: 0,
                      child: ColoredBox(color: colors.card),
                    ),
                  Positioned(
                    left: TdSize.sp5,
                    top: TdSize.sp5,
                    child: Icon(TdIcons.moon, size: 11, color: colors.mut),
                  ),
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _BarsPainter(
                        values: values,
                        accentIndex: accentIndex,
                        low: colors.dl,
                        medium: colors.df,
                        high: colors.ink,
                        accent: colors.ac,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  static int? _lastIndex(List<StressHourPoint> values) {
    for (var index = values.length - 1; index >= 0; index--) {
      if (values[index].value != null) return index;
    }
    return null;
  }

  /// Sleep spans on the local wall clock; a night that crosses midnight draws
  /// one piece at each end of the day.
  static List<(double, double)> _shadeSpans(SleepSession? sleep) {
    if (sleep == null) return const [];
    final start = _minuteOfDay(sleep.startedAt);
    final end = _minuteOfDay(sleep.endedAt);
    if (start == end) return const [];
    return start < end ? [(start, end)] : [(0, end), (start, 1440)];
  }

  static double _minuteOfDay(DateTime instant) {
    final wall = istWallClock(instant);
    return (wall.hour * 60 + wall.minute).toDouble();
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.values,
    required this.accentIndex,
    required this.low,
    required this.medium,
    required this.high,
    required this.accent,
  });

  final List<StressHourPoint> values;
  final int? accentIndex;
  final Color low;
  final Color medium;
  final Color high;
  final Color accent;

  static const double _barWidth = 4;
  static const double _inset = 4;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= _inset * 2) return;
    final step = (size.width - _inset * 2) / 47;
    final paint = Paint();
    for (var index = 0; index < values.length && index < 48; index++) {
      final value = values[index].value;
      if (value == null) continue;
      final ratio = (value / 100).clamp(0.0, 1.0);
      final height = ratio * _DayChart._barArea;
      paint.color = index == accentIndex
          ? accent
          : switch (stressZoneOf(value)) {
              StressZone.low => low,
              StressZone.medium => medium,
              StressZone.high => high,
            };
      final left = _inset + index * step;
      final top = size.height - _DayChart._floor - height;
      canvas.drawRRect(
        RRect.fromLTRBR(
          left,
          top,
          left + _barWidth,
          top + height,
          const Radius.circular(TdSize.rBar),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.accentIndex != accentIndex ||
      oldDelegate.low != low ||
      oldDelegate.medium != medium ||
      oldDelegate.high != high ||
      oldDelegate.accent != accent;
}
