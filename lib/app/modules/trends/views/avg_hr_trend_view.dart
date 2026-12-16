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
import 'package:heliolytics/app/modules/trends/views/trends_copy.dart';
import 'package:heliolytics/app/modules/trends/views/trend_metric_parts.dart';

/// The row id the Trends Avg HR notes use in their slots.
const String _noteRow = 'trends-avg-hr';

/// The room the OpenPencil day frame leaves around the Avg HR line and band: seven
/// bpm below the lower of the line minimum and the band low, and five bpm
/// above the higher of the line maximum and the band high. The band then
/// takes about half the 112 px chart, with more room below for low dips.
const double _bottomPad = 7;
const double _topPad = 5;

/// The copy the trend-disabled frame draws. A range other than Day is
/// selected and this metric has no long-range trend.
const String _offNote = 'W / M / 6M are off for this metric';
const String _handNote = 'one day at a time';

/// The Trends · Avg HR body: the Day frame and the trend-disabled frame.
class AvgHrTrendView extends StatelessWidget {
  const AvgHrTrendView({super.key, required this.controller});

  final TrendsController controller;

  @override
  Widget build(BuildContext context) {
    final day = controller.avgHrDay.value;
    return controller.period.value == TrendPeriod.day
        ? _day(context, day)
        : _disabled(context, day);
  }

  Widget _day(BuildContext context, AvgHrDaySummary? day) {
    final note = controller.noteFor(_noteRow);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _heroCard(day),
        _minuteCard(context, day),
        if (note != null) TdHandNote(note),
      ],
    );
  }

  Widget _disabled(BuildContext context, AvgHrDaySummary? day) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _offRow(context),
        _heroCard(day),
        const TrendNoRangeCard(
          caption: 'LONG-RANGE TREND',
          title: 'No long-range trend',
          reason: 'Day view only for this metric.',
        ),
        const TdHandNote(_handNote),
      ],
    );
  }

  Widget _heroCard(AvgHrDaySummary? day) => TrendDayValueCard(
    caption: 'AVG HR · ${TrendsCopy.dayName(controller)}',
    value: controller.avgHrValueText,
    unit: 'bpm',
    dateText: _dayLabel(controller.dayKey.value),
    statusWord: _chipWord(day?.chip),
  );

  Widget _offRow(BuildContext context) {
    final td = context.td;
    return Row(
      spacing: TdSize.sp6,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(TdIcons.lock, size: 13, color: td.dim),
        Text(
          _offNote,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsSm,
            fontWeight: TdWeight.fwRegular,
            color: td.mut,
          ),
        ),
      ],
    );
  }

  Widget _minuteCard(BuildContext context, AvgHrDaySummary? day) {
    final domain = _chartDomain(day);
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp16,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: context.td.card,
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
              ('Avg', controller.avgHrAverageText),
              ('Min', controller.avgHrMinText),
              ('Max', controller.avgHrMaxText),
            ],
          ),
          SizedBox(
            height: 112,
            child: TrendLineChart(
              points: day?.metric.chart ?? const [],
              bandLow: controller.avgHrBandLow,
              bandHigh: controller.avgHrBandHigh,
              minY: domain?.min,
              maxY: domain?.max,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const _AxisText('00:00'),
              _AxisText('${controller.avgHrPointsText} pts'),
              const _AxisText('23:59'),
            ],
          ),
        ],
      ),
    );
  }

  /// The OpenPencil's y range for the day chart: the lower of the line minimum and
  /// the band low, less seven bpm, up to the higher of the line maximum and
  /// the band high, plus five bpm. Null when the line has no values.
  ({double min, double max})? _chartDomain(AvgHrDaySummary? day) {
    final values = [
      for (final point in day?.metric.chart ?? const <TrendChartPoint>[])
        if (point.value != null) point.value!,
    ];
    if (values.isEmpty) return null;
    var low = values.reduce((a, b) => a < b ? a : b);
    var high = values.reduce((a, b) => a > b ? a : b);
    final bandLow = controller.avgHrBandLow;
    final bandHigh = controller.avgHrBandHigh;
    if (bandLow != null && bandLow < low) low = bandLow;
    if (bandHigh != null && bandHigh > high) high = bandHigh;
    return (min: low - _bottomPad, max: high + _topPad);
  }

  String _dayLabel(String dayKey) {
    final date = DateFormat('EEE d MMM').format(dayKeyToDate(dayKey));
    return '‹ ${date.toUpperCase()} ›';
  }

  String? _chipWord(AvgHrChip? chip) => switch (chip) {
    null => null,
    AvgHrChip.normal => 'normal',
    AvgHrChip.high => 'high',
    AvgHrChip.low => 'low',
  };
}

/// The small caption text at the ends and middle of the series axis.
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
