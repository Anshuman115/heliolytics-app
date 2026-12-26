// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/day_clocks.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/utils/stress_zones.dart';
import 'package:heliolytics/core/widgets/chart_clocks.dart';
import 'package:heliolytics/core/widgets/chart_summary.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/stress_zone_parts.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/zone_color.dart';
import 'package:heliolytics/modules/stress/controllers/stress_controller.dart';
import 'package:heliolytics/modules/stress/views/stress_copy.dart';

/// The day block: the half-hour chart with its sleep shade, or the note that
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
  Widget build(BuildContext context) => Obx(() => _card(context));

  /// The Rx reads sit inside this Obx, so a late reply redraws the card.
  Widget _card(BuildContext context) {
    final colors = context.td;
    final oneSample = state == StressPageState.oneSample;
    // Read in every state, so this Obx always watches the note.
    final served = controller.note;
    final note = oneSample
        ? null
        : state == StressPageState.noSleepStress
        ? StressCopy.noSleepSplit
        : served;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: oneSample ? TdSize.sp8 : TdSize.sp6,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: TdSize.sp8,
            children: [
              Text(
                controller.isToday
                    ? StressCopy.today
                    : controller.title.toUpperCase(),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwMedium,
                  color: colors.mut,
                  letterSpacing: TdSize.lsCaps,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
              if (note != null) TdHandNote(note),
            ],
          ),
          if (oneSample) const _HiddenChart() else _chart(context),
        ],
      ),
    );
  }

  Widget _chart(BuildContext context) {
    final values = [for (final point in controller.halfHours) point.value];
    final measured = values.nonNulls;
    final clocks = dayClocks(controller.dayKey);
    final latest = controller.latestValue;
    final latestAt = controller.latestAt;
    final latestTime = latestAt == null ? null : formatChartTime(latestAt);
    final shade = sleepMinutesOn(controller.dayKey, controller.sleep);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp6,
      children: [
        ChartSummary(
          label: ChartCopy.summary(
            metric: StressCopy.chartLabel,
            from: formatChartTime(clocks.first),
            to: formatChartTime(clocks.last),
            range: measured.isEmpty
                ? null
                : ChartCopy.range(
                    '${measured.reduce((a, b) => a < b ? a : b).round()}',
                    '${measured.reduce((a, b) => a > b ? a : b).round()}',
                    '',
                  ),
            latest: latest == null || latestTime == null
                ? null
                : ChartCopy.latest('$latest', '', latestTime),
            gaps: ChartCopy.missing(
              values.length - measured.length,
              values.length,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp6,
            children: [
              _DayChart(values: values, shade: shade),
              ChartClocks(times: clocks),
            ],
          ),
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: TdSize.sp12,
          runSpacing: TdSize.sp2,
          children: [
            Text(
              shade == null
                  ? StressCopy.halfHourAverages
                  : StressCopy.halfHourAveragesSleep,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwRegular,
                color: context.td.mut,
                height: 14 / TdSize.fsCaption,
              ),
            ),
            if (latestTime != null && measured.isNotEmpty)
              TdLegend(
                dotColor: context.td.acx,
                dotSize: TdSize.sp8,
                label: StressCopy.latestAt(latestTime),
                fontSize: TdSize.fsCaption,
              ),
          ],
        ),
      ],
    );
  }
}

class _HiddenChart extends StatelessWidget {
  const _HiddenChart();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      constraints: const BoxConstraints(minHeight: 92),
      padding: const EdgeInsets.all(TdSize.sp8),
      decoration: BoxDecoration(
        border: Border.all(color: colors.df, width: 1),
        borderRadius: BorderRadius.circular(TdSize.rLg),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: TdSize.sp8,
        children: [
          Icon(TdIcons.activity, size: 16, color: colors.dim),
          Flexible(
            child: Text(
              StressCopy.chartNeedsTwo,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwRegular,
                color: colors.mut,
                height: 17 / TdSize.fsLabel,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DayChart extends StatelessWidget {
  const _DayChart({required this.values, required this.shade});

  final List<double?> values;

  /// The minutes of this day the wearer slept.
  final (double from, double to)? shade;

  static const double _height = 92;

  /// The bars stand 4 px above the chart's floor; 0 to 100 fills the area,
  /// which leaves the latest dot its room above a full bar.
  static const double _barArea = 76;
  static const double _floor = 4;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      height: _height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          return Stack(
            children: [
              if (shade case (final from, final to))
                Positioned(
                  left: width * from / Duration.minutesPerDay,
                  width: width * (to - from) / Duration.minutesPerDay,
                  top: 0,
                  bottom: 0,
                  child: Container(
                    alignment: Alignment.topLeft,
                    padding: const EdgeInsets.all(TdSize.sp5),
                    decoration: BoxDecoration(
                      color: colors.well,
                      borderRadius: BorderRadius.circular(TdSize.rXs),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Icon(TdIcons.moon, size: 11, color: colors.mut),
                    ),
                  ),
                ),
              Positioned.fill(
                child: CustomPaint(
                  painter: _BarsPainter(values: values, colors: colors),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({required this.values, required this.colors});

  final List<double?> values;
  final TdColors colors;

  static const double _barWidth = 4;
  static const double _dotRadius = 3;

  /// A measured zero, and the least height of any other value above it.
  static const double _zeroBar = 2;
  static const double _minBar = 4;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 0) return;
    final slot = size.width / values.length;
    final floor = size.height - _DayChart._floor;
    final fill = Paint();
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    Offset? latest;
    for (final (index, value) in values.indexed) {
      if (value == null) continue;
      final height = ((value / 100).clamp(0.0, 1.0) * _DayChart._barArea).clamp(
        value == 0 ? _zeroBar : _minBar,
        _DayChart._barArea,
      );
      final centre = slot * (index + 0.5);
      final bar = RRect.fromLTRBR(
        centre - _barWidth / 2,
        floor - height,
        centre + _barWidth / 2,
        floor,
        const Radius.circular(TdSize.rBar),
      );
      final zone = stressZoneOf(value);
      canvas.drawRRect(bar, fill..color = stressZoneColor(colors, zone.index));
      final outline = stressZoneOutline(colors, zone);
      if (outline != null) {
        canvas.drawRRect(bar.deflate(0.5), stroke..color = outline);
      }
      latest = Offset(
        centre.clamp(_dotRadius, size.width - _dotRadius),
        floor - height - _dotRadius - 2,
      );
    }
    if (latest != null) {
      canvas.drawCircle(latest, _dotRadius, fill..color = colors.acx);
    }
  }

  @override
  bool shouldRepaint(_BarsPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.colors != colors;
}
