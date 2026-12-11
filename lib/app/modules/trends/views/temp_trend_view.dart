// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/trend_bands.dart';
import 'package:heliolytics/app/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trend_metric_parts.dart';

/// The in-range skin temp band the Pen frames shade, in degrees Celsius.
const double _tempBandLow = -0.5;
const double _tempBandHigh = 0.5;

/// The chart domain that places the in-range band where the Pen day and M
/// frames draw it. In a 112 px chart the band spans 52 px from 24 px down, so
/// one degree is 52 px and the domain is 2.1538 degrees tall: the top is
/// 0.5 + 24 / 52 = 0.9615 and the bottom is 0.5 - 88 / 52 = -1.1923.
const double _tempMinY = -1.1923;
const double _tempMaxY = 0.9615;

/// The chart domain the Pen W and 6M frames use: a 130 px chart with the band
/// from 41 px down, so one degree is 65 px and the top is
/// 0.5 + 41 / 65 = 1.1308.
const double _tempRangeMinY = -0.8692;
const double _tempRangeMaxY = 1.1308;

/// The Pen W and 6M frames draw a hand note between the hero and the chart.
/// When the server has no line for the period, the line's height is kept so
/// the chart, tiles and dots stay where Pen draws them.
const double _rangeNoteSpace = 28;

/// The row id the Trends Temp notes use in their slots.
const String _noteRow = 'trends-temp';

/// The Trends · Temp body: the Day frame and the W, M and 6M frames.
class TempTrendView extends StatelessWidget {
  const TempTrendView({super.key, required this.controller});

  final TrendsController controller;

  @override
  Widget build(BuildContext context) {
    return switch (controller.period.value) {
      TrendPeriod.day => _day(context),
      TrendPeriod.month => _month(context),
      TrendPeriod.week || TrendPeriod.sixMonths => _range(context),
    };
  }

  Widget _day(BuildContext context) {
    final day = controller.tempDay.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _dayCard(context, day),
        _minuteCard(context, day),
        TrendRowsCard(
          rows: [
            ('Last night', '${controller.tempLastNightText} °C'),
            ('Baseline', '${controller.tempBaselineText} °C'),
            ('In range', '${controller.tempInRangeText} nights'),
          ],
        ),
      ],
    );
  }

  Widget _dayCard(BuildContext context, TempDaySummary? day) {
    final td = context.td;
    final band = trendBand(BandedMetric.temp, day?.minute.value);
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp16,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp8,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp2,
              children: [
                const TrendCaption('SKIN TEMP · TODAY'),
                SizedBox(
                  height: TdSize.sp64,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    spacing: TdSize.sp6,
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.bottomLeft,
                          child: Text(
                            controller.tempValueText,
                            maxLines: 1,
                            style: TextStyle(
                              fontFamily: TdFont.fontSans,
                              fontSize: TdSize.fsDisplaySm,
                              fontWeight: TdWeight.fwBold,
                              color: td.ink,
                              letterSpacing: -2.5,
                              height: 1,
                            ),
                          ),
                        ),
                      ),
                      Text(
                        '°C',
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsValue,
                          fontWeight: TdWeight.fwSemibold,
                          color: td.mut,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp4,
            children: [
              Text(
                _dayLabel(controller.dayKey.value),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsXs,
                  fontWeight: TdWeight.fwRegular,
                  color: td.mut,
                  letterSpacing: 1.2,
                ),
              ),
              if (band != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: TdSize.sp6,
                    horizontal: TdSize.sp12,
                  ),
                  decoration: BoxDecoration(
                    color: td.ac,
                    borderRadius: BorderRadius.circular(TdSize.rPill),
                  ),
                  child: Text(
                    _bandWord(band),
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsSm,
                      fontWeight: TdWeight.fwBold,
                      color: td.onac,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _minuteCard(BuildContext context, TempDaySummary? day) {
    final td = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp16,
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
          const TrendCaption('MINUTE SERIES'),
          TrendStats(
            large: true,
            tiles: [
              ('Avg', _decimal(day?.minute.average)),
              ('Min', controller.tempMinText),
              ('Max', controller.tempMaxText),
            ],
          ),
          SizedBox(
            height: 112,
            child: TrendLineChart(
              points: day?.minute.chart ?? const [],
              bandLow: _tempBandLow,
              bandHigh: _tempBandHigh,
              minY: _tempMinY,
              maxY: _tempMaxY,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const _AxisText('00:00'),
              _AxisText('${controller.tempPointsText} pts'),
              const _AxisText('23:59'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _range(BuildContext context) {
    final trend = controller.tempTrend.value;
    final sixMonths = controller.period.value == TrendPeriod.sixMonths;
    final note = controller.noteFor(_noteRow);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TrendHero(
          caption: sixMonths
              ? 'SKIN TEMP · 6-MONTH AVG'
              : 'SKIN TEMP · 7-DAY AVG',
          todayValue: controller.tempRangeTodayText,
          value: controller.tempRangeAverageText,
          unit: '°C',
        ),
        if (note == null)
          const SizedBox(height: _rangeNoteSpace)
        else
          TdHandNote(note),
        TrendChartCard(
          chart: TrendLineChart(
            points: _rangePoints(trend?.points ?? const []),
            bandLow: _tempBandLow,
            bandHigh: _tempBandHigh,
            minY: _tempRangeMinY,
            maxY: _tempRangeMaxY,
          ),
          chartHeight: 130,
          gap: TdSize.sp10,
          periodLabel: trend == null
              ? ''
              : sixMonths
              ? _monthLabel(trend.fromDayKey, trend.toDayKey)
              : _weekLabel(trend.fromDayKey, trend.toDayKey),
        ),
        TrendBandTiles(
          counts: controller.bandCounts,
          labels: const ['In range', 'High', 'Low'],
        ),
        TrendDotsCard(
          title: sixMonths ? '6 MONTHS IN DOTS' : 'THE WEEK IN DOTS',
          chipWord: 'normal',
          chipBand: TrendBand.good,
          dots: controller.dots,
        ),
      ],
    );
  }

  Widget _month(BuildContext context) {
    final td = context.td;
    final trend = controller.tempTrend.value;
    final note = controller.noteFor(_noteRow);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp4,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(
            vertical: TdSize.sp16,
            horizontal: TdSize.sp20,
          ),
          decoration: BoxDecoration(
            color: td.card,
            borderRadius: BorderRadius.circular(TdSize.rCard),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp6,
            children: [
              _monthHero(context, trend),
              _monthNav(context, trend),
              SizedBox(
                height: 112,
                child: TrendLineChart(
                  points: _rangePoints(trend?.points ?? const []),
                  bandLow: _tempBandLow,
                  bandHigh: _tempBandHigh,
                  minY: _tempMinY,
                  maxY: _tempMaxY,
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _AxisText(trend == null ? '' : _shortDate(trend.fromDayKey)),
                  _AxisText(trend == null ? '' : _shortDate(trend.toDayKey)),
                ],
              ),
            ],
          ),
        ),
        TrendBandTiles(
          large: true,
          counts: controller.bandCounts,
          labels: const ['In range', 'High', 'Low'],
        ),
        TrendDotsCard(
          title: 'THE MONTH IN DOTS',
          chipWord: 'normal',
          chipBand: TrendBand.good,
          dots: controller.dots,
        ),
        if (note != null) TdHandNote(note),
      ],
    );
  }

  Widget _monthHero(BuildContext context, MetricTrendSummary? trend) {
    final td = context.td;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp8,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp2,
            children: [
              const TrendCaption('SKIN TEMP · 30-DAY AVG'),
              SizedBox(
                height: TdSize.sp64,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: TdSize.sp6,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.bottomLeft,
                        child: Text(
                          controller.tempRangeAverageText,
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsDisplaySm,
                            fontWeight: TdWeight.fwBold,
                            color: td.ink,
                            letterSpacing: -2.5,
                            height: 1,
                          ),
                        ),
                      ),
                    ),
                    Text(
                      '°C',
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsValue,
                        fontWeight: TdWeight.fwSemibold,
                        color: td.mut,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (trend != null)
          Container(
            padding: const EdgeInsets.symmetric(
              vertical: TdSize.sp8,
              horizontal: TdSize.sp13,
            ),
            decoration: BoxDecoration(
              color: td.ac,
              borderRadius: BorderRadius.circular(TdSize.rButton),
            ),
            child: Row(
              spacing: TdSize.sp6,
              children: [
                Icon(TdIcons.arrowUpRight, size: TdSize.sp16, color: td.onac),
                Text(
                  controller.tempRangeTodayText,
                  style: TextStyle(
                    fontFamily: TdFont.fontHand,
                    fontSize: TdSize.fsHand,
                    fontWeight: TdWeight.fwBold,
                    color: td.onac,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _monthNav(BuildContext context, MetricTrendSummary? trend) {
    final td = context.td;
    final arrow = Container(
      width: TdSize.sp26,
      height: TdSize.sp26,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: td.well,
        borderRadius: BorderRadius.circular(TdSize.rToggle),
      ),
      child: Icon(TdIcons.chevronLeft, size: TdSize.sp14, color: td.mut),
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        arrow,
        Flexible(
          child: Text(
            trend == null ? '' : _monthLabel(trend.fromDayKey, trend.toDayKey),
            maxLines: 1,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsSm,
              fontWeight: TdWeight.fwMedium,
              color: td.mut,
            ),
          ),
        ),
        Container(
          width: TdSize.sp26,
          height: TdSize.sp26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: td.well,
            borderRadius: BorderRadius.circular(TdSize.rToggle),
          ),
          child: Icon(TdIcons.chevronRight, size: TdSize.sp14, color: td.mut),
        ),
      ],
    );
  }

  List<TrendChartPoint> _rangePoints(List<TrendPoint> points) => [
    for (var index = 0; index < points.length; index++)
      TrendChartPoint(x: index.toDouble(), value: points[index].value),
  ];

  String _dayLabel(String dayKey) {
    final date = DateFormat('EEE d MMM').format(dayKeyToDate(dayKey));
    return '‹ ${date.toUpperCase()} ›';
  }

  String _shortDate(String dayKey) =>
      DateFormat('d MMM').format(dayKeyToDate(dayKey));

  String _weekLabel(String fromDayKey, String toDayKey) {
    final from = DateFormat('d').format(dayKeyToDate(fromDayKey));
    final to = _shortDate(toDayKey);
    return '$from – $to';
  }

  String _monthLabel(String fromDayKey, String toDayKey) =>
      '${_shortDate(fromDayKey)} – ${_shortDate(toDayKey)}';

  String _bandWord(TrendBand band) => switch (band) {
    TrendBand.good => 'normal',
    TrendBand.fair => 'high',
    TrendBand.low => 'low',
  };

  String _decimal(double? value) =>
      value == null ? '—' : value.toStringAsFixed(1);
}

/// The small caption text at the ends and middle of a series axis.
class _AxisText extends StatelessWidget {
  const _AxisText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsCaption,
        fontWeight: TdWeight.fwRegular,
        color: context.td.mut,
      ),
    );
  }
}
