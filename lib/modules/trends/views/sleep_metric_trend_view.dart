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
import 'package:heliolytics/modules/trends/views/trend_metric_parts.dart';
import 'package:heliolytics/modules/trends/views/trend_plots.dart';
import 'package:heliolytics/modules/trends/views/trends_copy.dart';

/// The two rows ticket 045 draws with the sleep-night layout.
enum SleepMetricKind { sleepHrs, inBed }

/// The OpenPencil W, M and 6M frames draw a hand note below the dots. When the
/// server has no line for the period, the line's height is kept so the cards
/// stay where OpenPencil draws them.
const double _rangeNoteSpace = 28;

/// The OpenPencil range frames draw a 112 px bar chart and scale it to ten hours.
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
      TrendPeriod.year => _range(context),
    };
  }

  Widget _dayFrame(BuildContext context) {
    final day = _day;
    final note = controller.noteFor(_noteRow);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TrendDayValueCard(
          caption:
              '${_isSleep ? 'SLEEP' : 'TIME IN BED'} · '
              '${TrendsCopy.nightName(controller).toUpperCase()}',
          value: _isSleep
              ? controller.sleepHrsValueText
              : controller.inBedValueText,
          unit: 'h',
          statusWord: _dayPill(day),
        ),
        TrendMonthCompareCard(
          delta: _isSleep
              ? controller.sleepHrsDeltaText
              : controller.inBedDeltaText,
          unit: 'h',
          note: TrendsCopy.monthComparison(
            day?.metric.delta == null ? null : day!.metric.delta! / 60,
            decimals: 1,
          ),
        ),
        TrendRowsCard(
          caption: TrendsCopy.nightName(controller).toUpperCase(),
          divided: true,
          rows: _dayRows(day),
        ),
        if (note != null) TdHandNote(note),
      ],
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
          perRow: sixMonths ? 10 : null,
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
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp16,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          TrendCardHero(
            caption: _rangeCaption(period),
            value: _isSleep
                ? controller.sleepHrsRangeAverageText
                : controller.inBedRangeAverageText,
            unit: 'h',
            trailing: trend == null
                ? null
                : TrendLatestChip(
                    label: TrendsCopy.dayName(controller),
                    value: _isSleep
                        ? controller.sleepHrsRangeTodayText
                        : controller.inBedRangeTodayText,
                  ),
          ),
          TrendPeriodNav(label: trend == null ? '' : _rangeLabel(trend)),
          TrendRangeBars(
            metric: TrendsCopy.metricLabel(
              _isSleep ? TrendsMetric.sleepHrs : TrendsMetric.inBed,
            ),
            unit: 'h',
            values: [
              for (final point in trend?.points ?? const <TrendPoint>[])
                point.value,
            ],
            colors: _barColors(context, trend, period),
            fromDayKey: trend?.fromDayKey,
            toDayKey: trend?.toDayKey,
            height: _barChartHeight,
            gap: period == TrendPeriod.month ? TdSize.sp3 : TdSize.sp6,
            format: (minutes) => trendOneDecimal(minutes / 60),
            maxY: _barMaxMinutes,
            months: period == TrendPeriod.sixMonths,
          ),
        ],
      ),
    );
  }

  /// The OpenPencil range frames draw every bar in ink except today's accent. The
  /// six-month frame instead matches each bar to its month dot.
  List<Color> _barColors(
    BuildContext context,
    MetricTrendSummary? trend,
    TrendPeriod period,
  ) {
    final td = context.td;
    if (period == TrendPeriod.sixMonths) {
      return trendSixMonthBarColors(td, controller.dots);
    }
    final points = trend?.points ?? const <TrendPoint>[];
    return [
      for (var index = 0; index < points.length; index++)
        index == points.length - 1 ? td.ac : td.dg,
    ];
  }

  String _rangeCaption(TrendPeriod period) {
    final name = _isSleep ? 'SLEEP' : 'TIME IN BED';
    return switch (period) {
      TrendPeriod.week => '$name · 7-DAY AVG',
      TrendPeriod.month => '$name · 30-DAY AVG',
      _ => '$name ·\n6-MONTH AVG',
    };
  }

  String _rangeLabel(MetricTrendSummary trend) =>
      '${TrendsCopy.axisDate(trend.fromDayKey)} – '
      '${TrendsCopy.axisDate(trend.toDayKey)}';

  String _percent(String value) => value == '—' ? value : '$value%';
}
