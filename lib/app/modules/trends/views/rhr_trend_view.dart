// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/app/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trends_copy.dart';
import 'package:heliolytics/app/modules/trends/views/trend_metric_parts.dart';

/// The resting-heart-rate bar's domain, read from the OpenPencil scale labels.
const double _rhrScaleMin = 40;
const double _rhrScaleMax = 70;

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
    final today = day?.value;
    final delta = day?.delta;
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
        spacing: TdSize.sp8,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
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
          SizedBox(
            height: TdSize.sp22,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  today == null
                      ? 'Today —'
                      : 'Today ${controller.rhrValueText}',
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsTitle,
                    fontWeight: TdWeight.fwBold,
                    color: td.ink,
                  ),
                ),
                Text(
                  delta == null
                      ? controller.rhrDeltaText
                      : '${controller.rhrDeltaText} '
                            '${delta < 0 ? '↓' : '↑'}',
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsLabel,
                    fontWeight: TdWeight.fwBold,
                    color: td.acx,
                  ),
                ),
              ],
            ),
          ),
          _Bar(today: today, baseline: baseline),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '40',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsXs,
                  fontWeight: TdWeight.fwRegular,
                  color: td.dim,
                ),
              ),
              Text(
                '70',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsXs,
                  fontWeight: TdWeight.fwRegular,
                  color: td.dim,
                ),
              ),
            ],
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
          todayValue: controller.rhrRangeTodayText,
          value: controller.rhrRangeAverageText,
          unit: 'bpm',
        ),
        if (note == null)
          const SizedBox(height: _noteSpace)
        else
          TdHandNote(note, size: TdHandNoteSize.h3),
        TrendChartCard(
          chart: TrendLineChart(
            points: _rangePoints(trend?.points ?? const []),
            bandLow: controller.rhrBandLow,
            bandHigh: controller.rhrBandHigh,
            minY: 40,
            maxY: 70,
          ),
          chartHeight: controller.period.value == TrendPeriod.month ? 126 : 130,
          gap: TdSize.sp10,
          periodLabel: trend == null
              ? ''
              : _rangeLabel(trend.fromDayKey, trend.toDayKey),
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

  List<TrendChartPoint> _rangePoints(List<TrendPoint> points) => [
    for (var index = 0; index < points.length; index++)
      TrendChartPoint(x: index.toDouble(), value: points[index].value),
  ];

  String _averageCaption(TrendPeriod period) => switch (period) {
    TrendPeriod.day => '',
    TrendPeriod.week => 'AVERAGE · 7 DAYS',
    TrendPeriod.month => 'AVERAGE · 30 DAYS',
    TrendPeriod.sixMonths => 'AVERAGE · 6 MONTHS',
    TrendPeriod.year => 'AVERAGE · 6 MONTHS',
  };

  String _rangeLabel(String fromDayKey, String toDayKey) {
    final format = DateFormat('MMM d');
    final from = format.format(dayKeyToDate(fromDayKey)).toUpperCase();
    final to = format.format(dayKeyToDate(toDayKey)).toUpperCase();
    return '$from – $to';
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.today, required this.baseline});

  final double? today;
  final double? baseline;

  double _fraction(num value) =>
      ((value - _rhrScaleMin) / (_rhrScaleMax - _rhrScaleMin)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: TdSize.sp16,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final value = today;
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
