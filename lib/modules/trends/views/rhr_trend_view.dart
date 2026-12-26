// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/modules/trends/views/trends_copy.dart';
import 'package:heliolytics/modules/trends/views/trend_metric_parts.dart';
import 'package:heliolytics/modules/trends/views/trend_plots.dart';

/// The resting-heart-rate bar's domain, read from the OpenPencil scale labels.
/// It grows by whole tens until it holds the reading, the baseline and the
/// usual range.
const double _rhrScaleMin = 40;
const double _rhrScaleMax = 70;

(double low, double high) _rhrScale(List<double?> values) {
  var low = _rhrScaleMin;
  var high = _rhrScaleMax;
  for (final value in values.nonNulls) {
    if (value < low) low = (value / 10).floorToDouble() * 10;
    if (value > high) high = (value / 10).ceilToDouble() * 10;
  }
  return (low, high);
}

/// The height the OpenPencil gives a hand note line, kept when the server has no
/// line so the chart below stays in place.
const double _noteSpace = 28;

/// The row id the Trends RHR notes use in their slots.
const String _noteRow = 'trends-rhr';

/// The Trends · RHR body: the Day frame and the W, M and 6M frames.
class RhrTrendView extends StatelessWidget {
  const RhrTrendView({super.key, required this.controller});

  final TrendsController controller;

  @override
  Widget build(BuildContext context) {
    if (controller.period.value == TrendPeriod.day) return _day(context);
    return _range(context);
  }

  Widget _day(BuildContext context) {
    final day = controller.rhrDay.value;
    final note = controller.noteFor(_noteRow);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TrendHero(
          caption: '${TrendsCopy.dayName(controller)} · RESTING',
          value: controller.rhrValueText,
          unit: 'bpm',
        ),
        _baselineCard(context, day),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: TdSize.sp2),
          child: Text(
            'Recorded once per night',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwRegular,
              color: context.td.mut,
            ),
          ),
        ),
        if (note != null) TdHandNote(note, size: TdHandNoteSize.h3),
      ],
    );
  }

  Widget _baselineCard(BuildContext context, MetricDaySummary? day) {
    final td = context.td;
    final baseline = day?.baseline;
    final reading = day?.value;
    final delta = day?.delta;
    final moved = delta == null ? 0 : double.parse(delta.toStringAsFixed(1));
    final scale = _rhrScale([
      reading,
      baseline,
      controller.rhrBandLow,
      controller.rhrBandHigh,
    ]);
    final scaleStyle = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsXs,
      fontWeight: TdWeight.fwRegular,
      color: td.dim,
    );
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: TdSize.sp8,
            children: [
              const TrendCaption('30-DAY BASELINE'),
              Text(
                baseline == null ? '—' : '${controller.rhrBaselineText} bpm',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsSm,
                  fontWeight: TdWeight.fwRegular,
                  color: td.mut,
                ),
              ),
            ],
          ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: TdSize.sp8,
            children: [
              Text(
                '${TrendsCopy.dayLabel(controller)} '
                '${controller.rhrValueText}',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsTitle,
                  fontWeight: TdWeight.fwBold,
                  color: td.ink,
                ),
              ),
              Text(
                moved == 0
                    ? controller.rhrDeltaText
                    : '${controller.rhrDeltaText} ${moved < 0 ? '↓' : '↑'}',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwBold,
                  color: td.acx,
                ),
              ),
            ],
          ),
          ExcludeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp8,
              children: [
                _Bar(reading: reading, baseline: baseline, scale: scale),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(trendWhole(scale.$1), style: scaleStyle),
                    Text(trendWhole(scale.$2), style: scaleStyle),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _range(BuildContext context) {
    final trend = controller.rhrTrend.value;
    final note = controller.noteFor(_noteRow);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TrendHero(
          caption: _averageCaption(controller.period.value),
          todayValue: controller.isToday ? controller.rhrRangeTodayText : null,
          value: controller.rhrRangeAverageText,
          unit: 'bpm',
        ),
        if (note == null)
          const SizedBox(height: _noteSpace)
        else
          TdHandNote(note, size: TdHandNoteSize.h3),
        TrendChartCard(
          chart: TrendRangeLine(
            metric: TrendsCopy.metricLabel(TrendsMetric.rhr),
            unit: 'bpm',
            points: trend?.points ?? const [],
            fromDayKey: trend?.fromDayKey,
            toDayKey: trend?.toDayKey,
            height: controller.period.value == TrendPeriod.month ? 126 : 130,
            bandLow: controller.rhrBandLow,
            bandHigh: controller.rhrBandHigh,
            minY: _rhrScaleMin,
            maxY: _rhrScaleMax,
          ),
        ),
        TrendStats(
          tiles: [
            ('DAYS', controller.rhrRangeDaysText),
            ('MIN', controller.rhrRangeMinText),
            ('MAX', controller.rhrRangeMaxText),
          ],
        ),
      ],
    );
  }

  String _averageCaption(TrendPeriod period) => switch (period) {
    TrendPeriod.day => '',
    TrendPeriod.week => 'AVERAGE · 7 DAYS',
    TrendPeriod.month => 'AVERAGE · 30 DAYS',
    TrendPeriod.sixMonths => 'AVERAGE · 6 MONTHS',
    TrendPeriod.year => 'AVERAGE · 6 MONTHS',
  };
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.reading,
    required this.baseline,
    required this.scale,
  });

  final double? reading;
  final double? baseline;
  final (double low, double high) scale;

  double _fraction(num value) =>
      ((value - scale.$1) / (scale.$2 - scale.$1)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: TdSize.sp16,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final value = reading;
          final fill = value == null
              ? 0.0
              : (width * _fraction(value)).clamp(0.0, width);
          final centre = baseline;
          final tick = centre == null
              ? null
              : (width * _fraction(centre)).clamp(0.0, width);
          return Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: TdSize.sp5,
                child: Container(
                  height: TdSize.sp7,
                  decoration: BoxDecoration(
                    color: td.well,
                    borderRadius: BorderRadius.circular(TdSize.rXs),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                top: TdSize.sp5,
                width: fill,
                child: Container(
                  height: TdSize.sp7,
                  decoration: BoxDecoration(
                    color: td.ac,
                    borderRadius: BorderRadius.circular(TdSize.rXs),
                  ),
                ),
              ),
              if (tick != null)
                Positioned(
                  left: tick - TdSize.sp1,
                  top: TdSize.sp1,
                  child: Container(
                    width: TdSize.sp2,
                    height: TdSize.sp15,
                    decoration: BoxDecoration(
                      color: td.ink,
                      borderRadius: BorderRadius.circular(TdSize.rPill),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
