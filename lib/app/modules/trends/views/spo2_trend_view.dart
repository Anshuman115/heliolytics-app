// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/app/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trends_copy.dart';
import 'package:heliolytics/app/modules/trends/views/trend_metric_parts.dart';

/// The normal range the SpO2 frame shades, read from its caption.
const double _spo2BandLow = 95;
const double _spo2BandHigh = 100;

/// The height the OpenPencil gives a hand note line, kept when the server has no
/// line so the chart below stays in place.
const double _noteSpace = 28;

/// The row id the Trends SpO2 notes use in their slots.
const String _noteRow = 'trends-spo2';

/// The Trends · SpO2 body: the Day frame and the W, M and 6M frames.
class Spo2TrendView extends StatelessWidget {
  const Spo2TrendView({super.key, required this.controller});

  final TrendsController controller;

  @override
  Widget build(BuildContext context) {
    if (controller.period.value == TrendPeriod.day) return _day(context);
    return _range(context);
  }

  Widget _day(BuildContext context) {
    final day = controller.spo2Day.value;
    final note = controller.noteFor(_noteRow);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TrendHero(
          caption: '${TrendsCopy.dayName(controller)} · AVERAGE',
          value: controller.spo2ValueText,
          unit: '%',
        ),
        TrendStats(
          tiles: [
            ('AVG', controller.spo2AverageText),
            ('MIN', controller.spo2MinText),
            ('MAX', controller.spo2MaxText),
            ('PTS', controller.spo2PointsText),
          ],
        ),
        TrendChartCard(
          chart: TrendLineChart(
            points: day?.chart ?? const [],
            bandLow: _spo2BandLow,
            bandHigh: _spo2BandHigh,
            minY: 91.5,
            maxY: 100.5,
          ),
          chartHeight: 150,
          caption: 'Normal range shaded · 95–100%',
        ),
        if (note != null) TdHandNote(note, size: TdHandNoteSize.h3),
      ],
    );
  }

  Widget _range(BuildContext context) {
    final trend = controller.spo2Trend.value;
    final note = controller.noteFor(_noteRow);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TrendHero(
          caption: _averageCaption(controller.period.value),
          todayValue: controller.spo2RangeTodayText,
          value: controller.spo2RangeAverageText,
          unit: '%',
        ),
        if (note == null)
          const SizedBox(height: _noteSpace)
        else
          TdHandNote(note, size: TdHandNoteSize.h3),
        TrendChartCard(
          chart: TrendLineChart(
            points: _rangePoints(trend?.points ?? const []),
            bandLow: _spo2BandLow,
            bandHigh: _spo2BandHigh,
            minY: 91.5,
            maxY: 100.5,
          ),
          chartHeight: controller.period.value == TrendPeriod.month ? 126 : 130,
          gap: TdSize.sp10,
          periodLabel: trend == null
              ? ''
              : _rangeLabel(trend.fromDayKey, trend.toDayKey),
        ),
        TrendStats(
          tiles: [
            ('DAYS', controller.spo2RangeDaysText),
            ('MIN', controller.spo2RangeMinText),
            ('MAX', controller.spo2RangeMaxText),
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
