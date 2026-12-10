// ignore_for_file: deprecated_member_use

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';

/// Pen chart geometry for the Stress ranges. The token set has no chart sizes.
const double _weekChartHeight = 120;
const double _monthChartHeight = 110;
const double _sixMonthChartHeight = 130;

/// The hourly trace's bar area and intensity split, read off the Pen.
const double _traceHeight = 60;
const double _traceBarsHeight = 56;
const double _traceHighMin = 35;

/// Range bar display bands read off the Pen (green below 50, gray 50 to 70,
/// accent above). Pending owner confirmation; the served counts use the
/// app's stress zones (40/80), and the Pen's month sample is not consistent
/// with either band.
const double _stressCalmMax = 50;
const double _stressHighMin = 70;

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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _dayHero(context, day),
        _gauge(context, day),
        _noteSlot(context, _dayNote(day)),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _rangeHero(context, period),
        _noteSlot(context, ''),
        _chartCard(context, trend, period),
        _rangeStats(context),
      ],
    );
  }

  Widget _dayHero(BuildContext context, StressDaySummary day) {
    final td = context.td;
    final average = day.average;
    final latestAt = day.latestAt;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _caption(context, _dayHeading()),
              Text(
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
            ],
          ),
        ),
        if (average != null)
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp5,
            children: [
              Container(
                height: TdSize.sp26 + TdSize.sp1,
                padding: const EdgeInsets.symmetric(
                  vertical: TdSize.sp5,
                  horizontal: TdSize.sp12,
                ),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: td.ac,
                  borderRadius: BorderRadius.circular(TdSize.rPill),
                ),
                child: Text(
                  _zoneShort(stressZoneOf(average)),
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBody,
                    fontWeight: TdWeight.fwSemibold,
                    color: td.onac,
                  ),
                ),
              ),
              if (latestAt != null)
                Text(
                  'latest ${formatChartTime(latestAt)}',
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwRegular,
                    color: td.mut,
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _gauge(BuildContext context, StressDaySummary day) {
    final td = context.td;
    final average = day.average;
    return Padding(
      padding: const EdgeInsets.only(right: TdSize.sp40),
      child: SizedBox(
        height: TdSize.sp16,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final fill = average == null
                ? 0.0
                : (width * average / 100).clamp(0.0, width);
            final tick = (width * stressMediumMin / 100).clamp(0.0, width);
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
      ),
    );
  }

  Widget _dayChart(BuildContext context, StressDaySummary day) {
    final td = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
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
          SizedBox(
            height: _traceHeight,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return Stack(
                  children: [
                    ..._sleepSpans(context, day.sleep, width),
                    Positioned(
                      left: TdSize.sp4,
                      right: TdSize.sp4,
                      top: 0,
                      height: _traceBarsHeight,
                      child: _hourBars(context, day.hours),
                    ),
                  ],
                );
              },
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '00:00 · sleep shaded',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsXs,
                  fontWeight: TdWeight.fwRegular,
                  color: td.dim,
                ),
              ),
              Text(
                '23:59',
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

  List<Widget> _sleepSpans(
    BuildContext context,
    SleepSession? sleep,
    double width,
  ) {
    if (sleep == null) return const [];
    final start = _hourOf(istWallClock(sleep.startedAt));
    final end = _hourOf(istWallClock(sleep.endedAt));
    final spans = start <= end ? [(start, end)] : [(0.0, end), (start, 24.0)];
    final color = context.td.well;
    return [
      for (final (from, to) in spans)
        if (to > from)
          Positioned(
            left: width * from / 24,
            width: width * (to - from) / 24,
            top: 0,
            bottom: 0,
            child: ColoredBox(color: color),
          ),
    ];
  }

  Widget _hourBars(BuildContext context, List<StressHourPoint> hours) {
    final td = context.td;
    const gap = TdSize.sp5;
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = hours.length;
        final width = count == 0
            ? 0.0
            : (constraints.maxWidth - gap * (count - 1)) / count;
        return BarChart(
          BarChartData(
            maxY: _traceBarsHeight,
            minY: 0,
            alignment: BarChartAlignment.spaceBetween,
            barGroups: [
              for (var index = 0; index < count; index++)
                BarChartGroupData(
                  x: index,
                  barRods: [
                    BarChartRodData(
                      toY: hours[index].value ?? 0,
                      width: width.clamp(0, double.infinity),
                      color: index == count - 1
                          ? td.ac
                          : (hours[index].value ?? 0) >= _traceHighMin
                          ? td.dl
                          : td.df,
                      borderRadius: BorderRadius.circular(TdSize.rBar),
                    ),
                  ],
                ),
            ],
            titlesData: const FlTitlesData(show: false),
            gridData: const FlGridData(show: false),
            borderData: FlBorderData(show: false),
            barTouchData: BarTouchData(enabled: false),
          ),
        );
      },
    );
  }

  Widget _zoneSplit(BuildContext context, StressDaySummary day) {
    final td = context.td;
    final split = day.duringSleep;
    final whole = day.wholeDay;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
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
            children: [
              _caption(context, 'DURING SLEEP'),
              Text(
                _sleepSplitText(split),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwBold,
                  color: td.ink,
                ),
              ),
            ],
          ),
          _zoneBar(context, [
            (split.percentIn(StressZone.low), td.dg),
            (split.percentIn(StressZone.medium), td.df),
            (split.percentIn(StressZone.high), td.ac),
          ]),
          Text(
            'Low ${split.percentIn(StressZone.low)} · '
            'Med ${split.percentIn(StressZone.medium)} · '
            'High ${split.percentIn(StressZone.high)}',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwRegular,
              color: td.mut,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _caption(context, 'WHOLE DAY'),
              Text(
                'minutes per zone',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwRegular,
                  color: td.mut,
                ),
              ),
            ],
          ),
          _zoneBar(context, [
            (whole.minutesIn(StressZone.low), td.dg),
            (whole.minutesIn(StressZone.medium), td.df),
            (whole.minutesIn(StressZone.high), td.ac),
          ]),
          Row(
            spacing: TdSize.sp8,
            children: [
              _stat(context, 'LOW', controller.stressWholeDayLowText),
              _stat(context, 'MED', controller.stressWholeDayMediumText),
              _stat(context, 'HIGH', controller.stressWholeDayHighText),
            ],
          ),
        ],
      ),
    );
  }

  Widget _zoneBar(BuildContext context, List<(int, Color)> parts) {
    final td = context.td;
    final total = parts.fold<int>(0, (sum, part) => sum + part.$1);
    if (total <= 0) {
      return Container(
        height: TdSize.sp8,
        decoration: BoxDecoration(
          color: td.well,
          borderRadius: BorderRadius.circular(TdSize.rXs),
        ),
      );
    }
    return SizedBox(
      height: TdSize.sp8,
      child: Row(
        spacing: TdSize.sp2,
        children: [
          for (final (value, color) in parts)
            if (value > 0)
              Expanded(
                flex: value,
                child: Container(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(TdSize.rXs),
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _rangeHero(BuildContext context, TrendPeriod period) {
    final td = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp2,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _caption(context, _averageCaption(period)),
            Container(
              height: TdSize.sp24 + TdSize.sp1,
              padding: const EdgeInsets.symmetric(
                vertical: TdSize.sp5,
                horizontal: TdSize.sp9,
              ),
              decoration: BoxDecoration(
                color: td.ink,
                borderRadius: BorderRadius.circular(TdSize.rPill),
              ),
              child: Row(
                spacing: TdSize.sp4,
                children: [
                  Text(
                    'TODAY',
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsTiny,
                      fontWeight: TdWeight.fwRegular,
                      color: td.mut,
                      letterSpacing: 1,
                    ),
                  ),
                  Text(
                    controller.stressTodayValueText,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsSm,
                      fontWeight: TdWeight.fwBold,
                      color: td.card,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        Text(
          controller.stressAverageText,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsDisplay,
            fontWeight: TdWeight.fwBold,
            color: td.ink,
            letterSpacing: -4,
            height: 0.95,
          ),
        ),
      ],
    );
  }

  Widget _chartCard(
    BuildContext context,
    StressTrendSummary trend,
    TrendPeriod period,
  ) {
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
        spacing: TdSize.sp10,
        children: [
          SizedBox(
            height: _chartHeight(period),
            child: _bars(context, trend, period),
          ),
          _periodNav(context, trend),
        ],
      ),
    );
  }

  Widget _bars(
    BuildContext context,
    StressTrendSummary trend,
    TrendPeriod period,
  ) {
    final points = trend.points;
    final gap = _barGap(period);
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = points.length;
        final width = count == 0
            ? 0.0
            : (constraints.maxWidth - gap * (count - 1)) / count;
        return BarChart(
          BarChartData(
            maxY: _chartHeight(period),
            minY: 0,
            alignment: BarChartAlignment.spaceBetween,
            barGroups: [
              for (var index = 0; index < count; index++)
                BarChartGroupData(
                  x: index,
                  barRods: [
                    BarChartRodData(
                      toY: points[index].value ?? 0,
                      width: width.clamp(0, double.infinity),
                      color: _barColor(context, trend, index),
                      borderRadius: BorderRadius.circular(TdSize.rBar),
                    ),
                  ],
                ),
            ],
            titlesData: const FlTitlesData(show: false),
            gridData: const FlGridData(show: false),
            borderData: FlBorderData(show: false),
            barTouchData: BarTouchData(enabled: false),
          ),
        );
      },
    );
  }

  Widget _periodNav(BuildContext context, StressTrendSummary trend) {
    final td = context.td;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        _navButton(
          context,
          icon: TdIcons.chevronLeft,
          background: td.well,
          color: td.ink,
        ),
        Text(
          _rangeLabel(trend),
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsXs,
            fontWeight: TdWeight.fwSemibold,
            color: td.mut,
            letterSpacing: 1,
          ),
        ),
        _navButton(
          context,
          icon: TdIcons.chevronRight,
          background: null,
          color: td.dim,
        ),
      ],
    );
  }

  Widget _navButton(
    BuildContext context, {
    required IconData icon,
    required Color? background,
    required Color color,
  }) {
    return Container(
      width: TdSize.sp26,
      height: TdSize.sp26,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(TdSize.rToggle),
      ),
      child: Icon(icon, size: TdSize.sp14, color: color),
    );
  }

  Widget _rangeStats(BuildContext context) {
    return Row(
      spacing: TdSize.sp8,
      children: [
        _stat(context, 'LOW', controller.stressLowText),
        _stat(context, 'MED', controller.stressMediumText),
        _stat(context, 'HIGH', controller.stressHighText),
      ],
    );
  }

  Widget _stat(BuildContext context, String label, String value) {
    final td = context.td;
    return Expanded(
      child: Container(
        height: TdSize.sp40 + TdSize.sp10,
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp8,
          horizontal: TdSize.sp10,
        ),
        decoration: BoxDecoration(
          color: td.well,
          borderRadius: BorderRadius.circular(TdSize.rTile),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp1,
          children: [
            Text(
              label,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsXs,
                fontWeight: TdWeight.fwRegular,
                color: td.mut,
                letterSpacing: 0.7,
              ),
            ),
            Text(
              value,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitleSm,
                fontWeight: TdWeight.fwBold,
                color: td.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _noteSlot(BuildContext context, String text) => SizedBox(
    height: TdSize.sp28,
    child: text.isEmpty
        ? null
        : Align(
            alignment: Alignment.centerLeft,
            child: Text(
              text,
              style: TextStyle(
                fontFamily: TdFont.fontHand,
                fontSize: TdSize.fsH3,
                fontWeight: TdWeight.fwSemibold,
                color: context.td.acx,
              ),
            ),
          ),
  );

  Widget _caption(BuildContext context, String text) => Text(
    text,
    style: TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsCaption,
      fontWeight: TdWeight.fwMedium,
      color: context.td.mut,
      letterSpacing: TdSize.lsCaps,
    ),
  );

  String _dayHeading() {
    final label = DateFormat(
      'EEE d MMM',
    ).format(dayKeyToDate(controller.dayKey.value)).toUpperCase();
    return controller.isToday ? 'TODAY · $label' : label;
  }

  String _dayNote(StressDaySummary day) {
    final average = day.average;
    if (average == null) return '';
    return stressZoneOf(average) == StressZone.low ? 'calm day' : '';
  }

  String _sleepSplitText(StressZoneBreakdown split) {
    if (!split.hasData) return '—';
    final average = split.average;
    final zone = split.zone;
    if (average == null || zone == null) return '—';
    return '${average.round()} · ${_zoneWord(zone)}';
  }

  String _averageCaption(TrendPeriod period) => switch (period) {
    TrendPeriod.day => '',
    TrendPeriod.week => 'AVERAGE · 7 DAYS',
    TrendPeriod.month => 'AVERAGE · 30 DAYS',
    TrendPeriod.sixMonths => 'AVERAGE · 6 MONTHS',
  };

  String _rangeLabel(StressTrendSummary trend) {
    final format = DateFormat('MMM d');
    final from = format.format(dayKeyToDate(trend.fromDayKey)).toUpperCase();
    final to = format.format(dayKeyToDate(trend.toDayKey)).toUpperCase();
    return '$from – $to';
  }

  String _zoneShort(StressZone zone) => switch (zone) {
    StressZone.low => 'LOW',
    StressZone.medium => 'MED',
    StressZone.high => 'HIGH',
  };

  String _zoneWord(StressZone zone) => switch (zone) {
    StressZone.low => 'low',
    StressZone.medium => 'medium',
    StressZone.high => 'high',
  };

  double _hourOf(DateTime wallClock) =>
      wallClock.hour + wallClock.minute / 60 + wallClock.second / 3600;

  double _chartHeight(TrendPeriod period) => switch (period) {
    TrendPeriod.day => _weekChartHeight,
    TrendPeriod.week => _weekChartHeight,
    TrendPeriod.month => _monthChartHeight,
    TrendPeriod.sixMonths => _sixMonthChartHeight,
  };

  double _barGap(TrendPeriod period) => switch (period) {
    TrendPeriod.day => TdSize.sp8,
    TrendPeriod.week => TdSize.sp8,
    TrendPeriod.month => TdSize.sp3,
    TrendPeriod.sixMonths => TdSize.sp8,
  };

  /// Bar colour by the Pen's display band, pending owner confirmation.
  Color _barColor(BuildContext context, StressTrendSummary trend, int index) {
    final td = context.td;
    if (index == trend.points.length - 1) return td.ac;
    final value = trend.points[index].value;
    if (value == null) return td.df;
    if (value < _stressCalmMax) return td.dg;
    if (value < _stressHighMin) return td.df;
    return td.ac;
  }
}
