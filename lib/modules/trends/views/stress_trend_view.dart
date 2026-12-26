import 'package:flutter/widgets.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/utils/stress_zones.dart';
import 'package:heliolytics/core/widgets/chart_summary.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/stress_zone_parts.dart';
import 'package:heliolytics/core/widgets/zone_color.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/modules/trends/views/trend_metric_parts.dart';
import 'package:heliolytics/modules/trends/views/trend_plots.dart';
import 'package:heliolytics/modules/trends/views/trends_copy.dart';

/// OpenPencil chart geometry for the Stress ranges. The token set has no chart sizes.
const double _weekChartHeight = 120;
const double _monthChartHeight = 110;
const double _sixMonthChartHeight = 130;

/// The height the OpenPencil gives a hand note line, kept when the server has no
/// line so the chart below stays in place.
const double _noteSpace = 28;

/// The row id the Trends Stress notes use in their slots.
const String _noteRow = 'trends-stress';

/// The hourly trace: the shade's height and the bars' share of it, which
/// leaves room for the latest dot above a full bar.
const double _traceHeight = 60;
const double _traceBarsHeight = 56;
const double _traceGap = TdSize.sp5;

/// The Trends · Stress body: Day, W, M and 6M.
class StressTrendView extends StatelessWidget {
  const StressTrendView({super.key, required this.controller});

  final TrendsController controller;

  @override
  Widget build(BuildContext context) {
    if (controller.period.value == TrendPeriod.day) {
      final day = controller.stressDay.value;
      return day == null ? const SizedBox.shrink() : _day(context, day);
    }
    final trend = controller.stressTrend.value;
    return trend == null
        ? const SizedBox.shrink()
        : _range(context, trend, controller.period.value);
  }

  Widget _day(BuildContext context, StressDaySummary day) {
    final note = controller.noteFor(_noteRow);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _dayHero(context, day),
        _gauge(context, day),
        if (note == null)
          const SizedBox(height: _noteSpace)
        else
          TdHandNote(note, size: TdHandNoteSize.h3),
        _dayChart(context, day),
        _zoneSplit(context, day),
      ],
    );
  }

  Widget _range(
    BuildContext context,
    StressTrendSummary trend,
    TrendPeriod period,
  ) {
    final note = controller.noteFor(_noteRow);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TrendHero(
          caption: _averageCaption(period),
          value: controller.stressAverageText,
          unit: '',
          todayValue: controller.isToday
              ? controller.stressTodayValueText
              : null,
        ),
        if (note == null)
          const SizedBox(height: _noteSpace)
        else
          TdHandNote(note, size: TdHandNoteSize.h3),
        _chartCard(context, trend, period),
        TrendStats(
          tiles: [
            (TrendsCopy.stressLow, controller.stressLowText),
            (TrendsCopy.stressMedium, controller.stressMediumText),
            (TrendsCopy.stressHigh, controller.stressHighText),
          ],
          markers: _zoneDots,
        ),
      ],
    );
  }

  static const List<Widget> _zoneDots = [
    StressZoneDot(zone: StressZone.low),
    StressZoneDot(zone: StressZone.medium),
    StressZoneDot(zone: StressZone.high),
  ];

  Widget _dayHero(BuildContext context, StressDaySummary day) {
    final td = context.td;
    final average = day.average;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: TdSize.sp8,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TrendCaption(TrendsCopy.dayAverage(controller)),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.bottomLeft,
                child: Text(
                  controller.stressValueText,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsDisplay,
                    fontWeight: TdWeight.fwBold,
                    color: td.ink,
                    letterSpacing: -4,
                    height: 0.95,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (average != null)
          TrendStatusPill(
            TrendsCopy.stressZone(stressZoneOf(average)).toUpperCase(),
          ),
      ],
    );
  }

  /// The average on the 0 to 100 scale, with a tick at each zone's start.
  Widget _gauge(BuildContext context, StressDaySummary day) {
    final td = context.td;
    final average = day.average;
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(right: TdSize.sp40),
        child: SizedBox(
          height: TdSize.sp16,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final fill = average == null
                  ? 0.0
                  : (width * average / 100).clamp(0.0, width);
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
                  for (final start in const [stressMediumMin, stressHighMin])
                    Positioned(
                      left: width * start / 100 - TdSize.sp1,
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
        ),
      ),
    );
  }

  Widget _dayChart(BuildContext context, StressDaySummary day) {
    final td = context.td;
    final values = [for (final hour in day.hours) hour.value];
    final zones = _zonesOf(values);
    final sleep = sleepMinutesOn(day.dayKey, day.sleep);
    final latestAt = day.latestAt;
    final latestIndex = values.lastIndexWhere((value) => value != null);
    final measured = values.nonNulls;
    final start = TrendsCopy.clockAt(0);
    final end = TrendsCopy.clockAt(trendDayLastMinute);
    final latestTime = latestAt == null ? null : formatChartTime(latestAt);
    final latestValue = day.latestValue;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          ChartSummary(
            label: ChartCopy.summary(
              metric: TrendsCopy.stressByHour,
              from: start,
              to: end,
              range: measured.isEmpty
                  ? null
                  : ChartCopy.range(
                      trendWhole(measured.reduce((a, b) => a < b ? a : b)),
                      trendWhole(measured.reduce((a, b) => a > b ? a : b)),
                      '',
                    ),
              latest: latestTime == null || latestValue == null
                  ? null
                  : ChartCopy.latest(
                      trendWhole(latestValue),
                      '',
                      latestTime,
                    ),
              gaps: ChartCopy.missing(
                values.length - measured.length,
                values.length,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp6,
              children: [
                SizedBox(
                  height: _traceHeight,
                  child: LayoutBuilder(
                    builder: (context, constraints) => Stack(
                      children: [
                        if (sleep case (final from, final to))
                          Positioned(
                            left: constraints.maxWidth * from / 1440,
                            width: constraints.maxWidth * (to - from) / 1440,
                            top: 0,
                            bottom: 0,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: td.well,
                                borderRadius: BorderRadius.circular(
                                  TdSize.rXs,
                                ),
                              ),
                            ),
                          ),
                        Positioned(
                          left: _traceGap / 2,
                          right: _traceGap / 2,
                          top: 0,
                          height: _traceBarsHeight,
                          child: TrendBarChart(
                            values: values,
                            colors: _zoneColors(td, zones),
                            outlines: _zoneOutlines(td, zones),
                            latest: latestIndex < 0 ? null : latestIndex,
                            gap: _traceGap,
                            maxY: _traceTop,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                TrendAxis(
                  start: sleep == null
                      ? start
                      : TrendsCopy.sleepShaded(start),
                  middle: latestTime,
                  middleAt: latestIndex < 0 ? null : (latestIndex + 0.5) / 24,
                  end: end,
                ),
              ],
            ),
          ),
          _legend(context, latest: latestIndex >= 0),
        ],
      ),
    );
  }

  /// The trace's domain top: 100 plus the room its latest dot needs.
  static const double _traceTop = 125;

  Widget _legend(BuildContext context, {required bool latest}) => Wrap(
    spacing: TdSize.sp14,
    runSpacing: TdSize.sp4,
    children: [
      for (final zone in StressZone.values)
        TdLegend(
          marker: StressZoneDot(zone: zone),
          label: TrendsCopy.stressZone(zone),
          fontSize: TdSize.fsCaption,
        ),
      if (latest)
        TdLegend(
          dotColor: context.td.acx,
          dotSize: TdSize.sp8,
          label: TrendsCopy.latest,
          fontSize: TdSize.fsCaption,
        ),
    ],
  );

  Widget _zoneSplit(BuildContext context, StressDaySummary day) {
    final td = context.td;
    final split = day.duringSleep;
    final whole = day.wholeDay;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          _splitHead(
            TrendsCopy.duringSleep,
            TextSpan(
              text: _sleepSplitText(split),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwBold,
                color: td.ink,
              ),
            ),
          ),
          StressZoneBar(
            weights: [
              for (final zone in StressZone.values) split.percentIn(zone),
            ],
          ),
          if (split.hasData)
            Text(
              [
                for (final zone in StressZone.values)
                  '${TrendsCopy.stressZone(zone)} ${split.percentIn(zone)}%',
              ].join(' · '),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwRegular,
                color: td.mut,
              ),
            ),
          _splitHead(
            TrendsCopy.wholeDay,
            TextSpan(
              text: whole.hasData
                  ? TrendsCopy.recorded(formatHoursMinutes(whole.total))
                  : '—',
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwRegular,
                color: td.mut,
              ),
            ),
          ),
          StressZoneBar(
            weights: [
              for (final zone in StressZone.values) whole.minutesIn(zone),
            ],
          ),
          TrendStats(
            tiles: [
              (TrendsCopy.stressLow, controller.stressWholeDayLowText),
              (TrendsCopy.stressMedium, controller.stressWholeDayMediumText),
              (TrendsCopy.stressHigh, controller.stressWholeDayHighText),
            ],
            markers: _zoneDots,
          ),
        ],
      ),
    );
  }

  Widget _splitHead(String title, TextSpan value) => MergeSemantics(
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: TdSize.sp8,
      children: [TrendCaption(title), Text.rich(value)],
    ),
  );

  Widget _chartCard(
    BuildContext context,
    StressTrendSummary trend,
    TrendPeriod period,
  ) {
    final td = context.td;
    final values = [for (final point in trend.points) point.value];
    final zones = _zonesOf(values);
    final measuredLast = values.isNotEmpty && values.last != null;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          TrendRangeBars(
            metric: TrendsCopy.metricLabel(TrendsMetric.stress),
            unit: '',
            values: values,
            colors: _zoneColors(td, zones),
            outlines: _zoneOutlines(td, zones),
            markLatest: true,
            fromDayKey: trend.fromDayKey,
            toDayKey: trend.toDayKey,
            height: switch (period) {
              TrendPeriod.day || TrendPeriod.week => _weekChartHeight,
              TrendPeriod.month => _monthChartHeight,
              TrendPeriod.sixMonths ||
              TrendPeriod.year => _sixMonthChartHeight,
            },
            gap: period == TrendPeriod.month ? TdSize.sp3 : TdSize.sp8,
            maxY: 100,
            months: period == TrendPeriod.sixMonths,
          ),
          _legend(context, latest: measuredLast),
        ],
      ),
    );
  }

  static List<StressZone?> _zonesOf(List<double?> values) => [
    for (final value in values) value == null ? null : stressZoneOf(value),
  ];

  static List<Color> _zoneColors(TdColors td, List<StressZone?> zones) => [
    for (final zone in zones)
      zone == null ? const Color(0x00000000) : stressZoneColor(td, zone.index),
  ];

  static List<Color?> _zoneOutlines(TdColors td, List<StressZone?> zones) => [
    for (final zone in zones)
      zone == null ? null : stressZoneOutline(td, zone),
  ];

  String _sleepSplitText(StressZoneBreakdown split) {
    final average = split.average;
    final zone = split.zone;
    if (!split.hasData || average == null || zone == null) return '—';
    return TrendsCopy.stressAverage(trendWhole(average), zone);
  }

  String _averageCaption(TrendPeriod period) => switch (period) {
    TrendPeriod.day => '',
    TrendPeriod.week => 'AVERAGE · 7 DAYS',
    TrendPeriod.month => 'AVERAGE · 30 DAYS',
    TrendPeriod.sixMonths => 'AVERAGE · 6 MONTHS',
    TrendPeriod.year => 'AVERAGE · 6 MONTHS',
  };
}
