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

/// The two rows ticket 045 draws with the sleep-night layout.
enum SleepMetricKind { sleepHrs, inBed }

/// The Pen W, M and 6M frames draw a hand note below the dots. When the
/// server has no line for the period, the line's height is kept so the cards
/// stay where Pen draws them.
const double _rangeNoteSpace = 28;

/// The Pen range frames draw a 112 px bar chart and scale it to ten hours.
const double _barChartHeight = 112;
const double _barMaxMinutes = 600;

/// The In bed W, M and 6M frames carry this fixed note in place of a server
/// line.
const String _inBedRangeNote = 'in bed, not asleep';

/// The shared body of the Trends · Sleep hrs and Trends · In bed rows: the
/// Day frame and the W, M and 6M frames.
class SleepMetricTrendView extends StatelessWidget {
  const SleepMetricTrendView({
    super.key,
    required this.controller,
    required this.kind,
  });

  final TrendsController controller;
  final SleepMetricKind kind;

  bool get _isSleep => kind == SleepMetricKind.sleepHrs;

  String get _noteRow => _isSleep ? 'trends-sleep-hrs' : 'trends-in-bed';

  SleepMetricDaySummary? get _day =>
      _isSleep ? controller.sleepHrsDay.value : controller.inBedDay.value;

  MetricTrendSummary? get _trend =>
      _isSleep ? controller.sleepHrsTrend.value : controller.inBedTrend.value;

  @override
  Widget build(BuildContext context) {
    return switch (controller.period.value) {
      TrendPeriod.day => _dayFrame(context),
      TrendPeriod.week ||
      TrendPeriod.month ||
      TrendPeriod.sixMonths => _range(context),
    };
  }

  Widget _dayFrame(BuildContext context) {
    final day = _day;
    final note = controller.noteFor(_noteRow);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _dayCard(context, day),
        _compareCard(context, day),
        TrendRowsCard(caption: 'LAST NIGHT', rows: _dayRows(day)),
        if (note != null) TdHandNote(note),
      ],
    );
  }

  Widget _dayCard(BuildContext context, SleepMetricDaySummary? day) {
    final td = context.td;
    final pill = _dayPill(day);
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
                TrendCaption(
                  _isSleep ? 'SLEEP · LAST NIGHT' : 'TIME IN BED · LAST NIGHT',
                ),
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
                            _isSleep
                                ? controller.sleepHrsValueText
                                : controller.inBedValueText,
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
                        'h',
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
              if (pill != null)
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
                    pill,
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

  Widget _compareCard(BuildContext context, SleepMetricDaySummary? day) {
    final td = context.td;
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
        spacing: TdSize.sp6,
        children: [
          const TrendCaption('VS 30-DAY AVERAGE'),
          SizedBox(
            height: TdSize.sp24 + TdSize.sp6,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: TdSize.sp6,
              children: [
                Text(
                  _isSleep
                      ? controller.sleepHrsDeltaText
                      : controller.inBedDeltaText,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsNum30,
                    fontWeight: TdWeight.fwBold,
                    color: td.ink,
                  ),
                ),
                Text(
                  'h',
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsLabel,
                    fontWeight: TdWeight.fwRegular,
                    color: td.mut,
                  ),
                ),
              ],
            ),
          ),
          Text(
            _isSleep ? 'above your month' : 'steady this month',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsSm,
              fontWeight: TdWeight.fwRegular,
              color: td.mut,
            ),
          ),
        ],
      ),
    );
  }

  List<(String, String)> _dayRows(SleepMetricDaySummary? day) => _isSleep
      ? [
          ('Lights out', controller.sleepHrsLightsOutText),
          ('Woke', controller.sleepHrsWokeText),
          ('Efficiency', _percent(controller.sleepHrsEfficiencyText)),
          ('In bed', controller.sleepHrsInBedText),
        ]
      : [
          ('Asleep', controller.inBedAsleepText),
          ('Awake', controller.inBedAwakeText),
          ('Efficiency', _percent(controller.inBedEfficiencyText)),
        ];

  String? _dayPill(SleepMetricDaySummary? day) {
    if (day == null) return null;
    if (_isSleep) {
      if (day.night.score == null) return null;
      return '${controller.sleepHrsScoreText} score';
    }
    if (day.night.efficiencyPct == null) return null;
    return '${controller.inBedEfficiencyText}%';
  }

  Widget _range(BuildContext context) {
    final period = controller.period.value;
    final trend = _trend;
    final sixMonths = period == TrendPeriod.sixMonths;
    final note = _isSleep ? controller.noteFor(_noteRow) : _inBedRangeNote;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp4,
      children: [
        _rangeCard(context, trend, period),
        TrendBandTiles(
          large: true,
          counts: controller.bandCounts,
          labels: const ['8h +', '7-8h', '< 7h'],
        ),
        TrendDotsCard(
          title: sixMonths
              ? '6 MONTHS IN DOTS'
              : period == TrendPeriod.week
              ? 'THE WEEK IN DOTS'
              : 'THE MONTH IN DOTS',
          chipWord: _isSleep ? 'in band' : 'long nights',
          chipBand: _isSleep ? TrendBand.fair : TrendBand.good,
          dots: controller.dots,
          maxPerRow: sixMonths ? 10 : null,
          rowGap: sixMonths ? TdSize.sp8 : null,
        ),
        if (note == null)
          const SizedBox(height: _rangeNoteSpace)
        else
          TdHandNote(note),
      ],
    );
  }

  Widget _rangeCard(
    BuildContext context,
    MetricTrendSummary? trend,
    TrendPeriod period,
  ) {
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
        spacing: TdSize.sp6,
        children: [
          _rangeHero(context, trend, period),
          _rangeNav(context, trend, period),
          SizedBox(
            height: _barChartHeight,
            child: TrendBarChart(
              values: [
                for (final point in trend?.points ?? const <TrendPoint>[])
                  point.value,
              ],
              gap: period == TrendPeriod.month ? TdSize.sp3 : TdSize.sp6,
              maxY: _barMaxMinutes,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _AxisText(
                trend == null ? '' : _axisLabel(trend.fromDayKey, period),
              ),
              _AxisText(
                trend == null ? '' : _axisLabel(trend.toDayKey, period),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _rangeHero(
    BuildContext context,
    MetricTrendSummary? trend,
    TrendPeriod period,
  ) {
    final td = context.td;
    final sixMonths = period == TrendPeriod.sixMonths;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp8,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp2,
            children: [
              SizedBox(
                height: sixMonths ? TdSize.sp24 + TdSize.sp4 : TdSize.sp14,
                child: Text(
                  _rangeCaption(period),
                  maxLines: 2,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwMedium,
                    color: td.mut,
                    letterSpacing: 1.3,
                    height: 14 / TdSize.fsCaption,
                  ),
                ),
              ),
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
                          _isSleep
                              ? controller.sleepHrsRangeAverageText
                              : controller.inBedRangeAverageText,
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
                      'h',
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
                  _isSleep
                      ? controller.sleepHrsRangeTodayText
                      : controller.inBedRangeTodayText,
                  style: TextStyle(
                    fontFamily: TdFont.fontHand,
                    fontSize: TdSize.fsHand,
                    fontWeight: TdWeight.fwBold,
                    color: td.onac,
                    height: 1,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _rangeNav(
    BuildContext context,
    MetricTrendSummary? trend,
    TrendPeriod period,
  ) {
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
            trend == null ? '' : _rangeLabel(trend, period),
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

  String _rangeCaption(TrendPeriod period) {
    final name = _isSleep ? 'SLEEP' : 'TIME IN BED';
    return switch (period) {
      TrendPeriod.week => '$name · 7-DAY AVG',
      TrendPeriod.month => '$name · 30-DAY AVG',
      _ => '$name ·\n6-MONTH AVG',
    };
  }

  String _rangeLabel(MetricTrendSummary trend, TrendPeriod period) =>
      '${_shortDate(trend.fromDayKey)} – ${_shortDate(trend.toDayKey)}';

  String _axisLabel(String dayKey, TrendPeriod period) =>
      period == TrendPeriod.sixMonths
      ? DateFormat('MMM').format(dayKeyToDate(dayKey))
      : _shortDate(dayKey);

  String _dayLabel(String dayKey) {
    final date = DateFormat('EEE d MMM').format(dayKeyToDate(dayKey));
    return '‹ ${date.toUpperCase()} ›';
  }

  String _shortDate(String dayKey) =>
      DateFormat('d MMM').format(dayKeyToDate(dayKey));

  String _percent(String value) => value == '—' ? value : '$value%';
}

/// The small caption text at the ends of a range axis.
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
