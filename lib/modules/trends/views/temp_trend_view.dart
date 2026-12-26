// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/data/models/trend_bands.dart';
import 'package:heliolytics/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/modules/trends/views/trends_copy.dart';
import 'package:heliolytics/modules/trends/views/trend_metric_parts.dart';
import 'package:heliolytics/modules/trends/views/trend_plots.dart';

/// The in-range skin temp band the OpenPencil frames shade, in degrees Celsius.
const double _tempBandLow = -0.5;
const double _tempBandHigh = 0.5;

/// The chart domain that places the in-range band where the OpenPencil day and M
/// frames draw it. In a 112 px chart the band spans 52 px from 24 px down, so
/// one degree is 52 px and the domain is 2.1538 degrees tall: the top is
/// 0.5 + 24 / 52 = 0.9615 and the bottom is 0.5 - 88 / 52 = -1.1923.
const double _tempMinY = -1.1923;
const double _tempMaxY = 0.9615;

/// The chart domain the OpenPencil W and 6M frames use: a 130 px chart with the band
/// from 41 px down, so one degree is 65 px and the top is
/// 0.5 + 41 / 65 = 1.1308.
const double _tempRangeMinY = -0.8692;
const double _tempRangeMaxY = 1.1308;

/// The OpenPencil W and 6M frames draw a hand note between the hero and the chart.
/// When the server has no line for the period, the line's height is kept so
/// the chart, tiles and dots stay where OpenPencil draws them.
const double _rangeNoteSpace = 28;

const String _bandCaption = 'In range shaded · -0.5 to +0.5 °C';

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
      TrendPeriod.week ||
      TrendPeriod.sixMonths ||
      TrendPeriod.year => _range(context),
    };
  }

  Widget _day(BuildContext context) {
    final day = controller.tempDay.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _dayCard(day),
        _minuteCard(context, day),
        TrendRowsCard(
          rows: [
            (
              TrendsCopy.nightName(controller),
              '${controller.tempLastNightText} °C',
            ),
            ('Baseline', '${controller.tempBaselineText} °C'),
            ('In range', '${controller.tempInRangeText} nights'),
          ],
        ),
      ],
    );
  }

  Widget _dayCard(TempDaySummary? day) {
    final band = trendBand(BandedMetric.temp, day?.minute.value);
    return TrendDayValueCard(
      caption: 'SKIN TEMP · ${TrendsCopy.dayName(controller)}',
      value: controller.tempValueText,
      unit: '°C',
      statusWord: band == null ? null : _bandWord(band),
    );
  }

  Widget _minuteCard(BuildContext context, TempDaySummary? day) {
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp16,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          const TrendCaption('MINUTE SERIES'),
          TrendStats(
            large: true,
            tiles: [
              (
                'Avg',
                switch (day?.minute.average) {
                  null => '—',
                  final average => trendSigned(average),
                },
              ),
              ('Min', controller.tempMinText),
              ('Max', controller.tempMaxText),
            ],
          ),
          TrendDayLine(
            metric: TrendsCopy.metricLabel(TrendsMetric.temp),
            unit: '°C',
            points: day?.minute.chart ?? const [],
            height: 112,
            format: trendSigned,
            bandLow: _tempBandLow,
            bandHigh: _tempBandHigh,
            minY: _tempMinY,
            maxY: _tempMaxY,
            count: controller.tempPointsText,
          ),
          Text(
            _bandCaption,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwRegular,
              color: context.td.mut,
            ),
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
          todayValue: controller.isToday ? controller.tempRangeTodayText : null,
          value: controller.tempRangeAverageText,
          unit: '°C',
        ),
        if (note == null)
          const SizedBox(height: _rangeNoteSpace)
        else
          TdHandNote(note),
        TrendChartCard(
          chart: _rangeLine(
            trend,
            height: 130,
            minY: _tempRangeMinY,
            maxY: _tempRangeMaxY,
          ),
        ),
        TrendBandTiles(
          counts: controller.bandCounts,
          labels: const ['In range', 'High', 'Low'],
        ),
        TrendDotsCard(
          title: sixMonths ? '6 MONTHS IN DOTS' : 'THE WEEK IN DOTS',
          chipWord: TrendsCopy.pillInRange,
          chipBand: TrendBand.good,
          dots: controller.dots,
        ),
      ],
    );
  }

  Widget _month(BuildContext context) {
    final trend = controller.tempTrend.value;
    final note = controller.noteFor(_noteRow);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp4,
      children: [
        TdCard(
          padding: const EdgeInsets.symmetric(
            vertical: TdSize.sp16,
            horizontal: TdSize.sp20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp6,
            children: [
              TrendCardHero(
                caption: 'SKIN TEMP · 30-DAY AVG',
                value: controller.tempRangeAverageText,
                unit: '°C',
                trailing: trend == null
                    ? null
                    : TrendLatestChip(
                        label: TrendsCopy.dayName(controller),
                        value: controller.tempRangeTodayText,
                      ),
              ),
              _rangeLine(
                trend,
                height: 112,
                minY: _tempMinY,
                maxY: _tempMaxY,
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
          chipWord: TrendsCopy.pillInRange,
          chipBand: TrendBand.good,
          dots: controller.dots,
        ),
        if (note != null) TdHandNote(note),
      ],
    );
  }

  TrendRangeLine _rangeLine(
    MetricTrendSummary? trend, {
    required double height,
    required double minY,
    required double maxY,
  }) => TrendRangeLine(
    metric: TrendsCopy.metricLabel(TrendsMetric.temp),
    unit: '°C',
    points: trend?.points ?? const [],
    fromDayKey: trend?.fromDayKey,
    toDayKey: trend?.toDayKey,
    height: height,
    format: trendSigned,
    bandLow: _tempBandLow,
    bandHigh: _tempBandHigh,
    bandName: TrendsCopy.inRange,
    minY: minY,
    maxY: maxY,
  );

  String _bandWord(TrendBand band) => switch (band) {
    TrendBand.good => TrendsCopy.pillInRange,
    TrendBand.fair => 'high',
    TrendBand.low => 'low',
  };
}
