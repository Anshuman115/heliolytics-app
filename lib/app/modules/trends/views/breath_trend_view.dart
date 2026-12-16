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

/// The normal range the Breath frame shades, read from its caption.
const double _breathBandLow = 12;
const double _breathBandHigh = 16;

/// The chart domain that places the 12–16 band where the OpenPencil day frame draws
/// it: the band spans 77 px of the 150 px chart, so one br/min is 19.25 px.
/// The band top (16) sits 46 px down, so the top of the domain is
/// 16 + 46 / 19.25 = 18.4. The band bottom (12) sits 123 px down, so the
/// bottom of the domain is 12 − 27 / 19.25 = 10.6.
const double _breathMinY = 10.6;
const double _breathMaxY = 18.4;

/// The height the OpenPencil gives a hand note line, kept when the server has no
/// line so the chart below stays in place.
const double _noteSpace = 28;

/// The row id the Trends Breath notes use in their slots.
const String _noteRow = 'trends-breath';

/// The Trends · Breath body: the Day frame and the W, M and 6M frames.
class BreathTrendView extends StatelessWidget {
  const BreathTrendView({super.key, required this.controller});

  final TrendsController controller;

  @override
  Widget build(BuildContext context) {
    if (controller.period.value == TrendPeriod.day) return _day(context);
    return _range(context);
  }

  Widget _day(BuildContext context) {
    final day = controller.breathDay.value;
    final note = controller.noteFor(_noteRow);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TrendHero(
          caption: '${TrendsCopy.dayName(controller)} · AVERAGE',
          value: controller.breathDayValueText,
          unit: 'br/min',
        ),
        TrendStats(
          tiles: [
            ('AVG', _decimal(day?.average)),
            ('MIN', _decimal(day?.min)),
            ('MAX', _decimal(day?.max)),
            ('PTS', _countText(day?.points)),
          ],
        ),
        TrendChartCard(
          chart: TrendLineChart(
            points: day?.chart ?? const [],
            bandLow: _breathBandLow,
            bandHigh: _breathBandHigh,
            minY: _breathMinY,
            maxY: _breathMaxY,
          ),
          chartHeight: 150,
          caption: 'Normal range shaded · 12–16',
        ),
        if (note != null) TdHandNote(note, size: TdHandNoteSize.h3),
      ],
    );
  }

  Widget _range(BuildContext context) {
    final trend = controller.breathTrend.value;
    final note = controller.noteFor(_noteRow);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TrendHero(
          caption: _averageCaption(controller.period.value),
          todayValue: _decimal(trend?.today),
          value: _decimal(trend?.average),
          unit: 'br/min',
        ),
        if (note == null)
          const SizedBox(height: _noteSpace)
        else
          TdHandNote(note, size: TdHandNoteSize.h3),
        TrendChartCard(
          chart: TrendLineChart(
            points: _rangePoints(trend?.points ?? const []),
            bandLow: _breathBandLow,
            bandHigh: _breathBandHigh,
            minY: _breathMinY,
            maxY: _breathMaxY,
          ),
          chartHeight: controller.period.value == TrendPeriod.month ? 126 : 130,
          gap: TdSize.sp10,
          periodLabel: trend == null
              ? ''
              : _rangeLabel(trend.fromDayKey, trend.toDayKey),
        ),
        TrendStats(
          tiles: [
            ('DAYS', _countText(trend?.daysWithData)),
            ('MIN', _decimal(trend?.min)),
            ('MAX', _decimal(trend?.max)),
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

  String _decimal(double? value) =>
      value == null ? '—' : value.toStringAsFixed(1);

  String _countText(int? value) => value?.toString() ?? '—';
}
