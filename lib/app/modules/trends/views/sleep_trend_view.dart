// ignore_for_file: deprecated_member_use

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';

/// Pen chart geometry for the Sleep ranges. The token set has no chart sizes.
const double _weekChartHeight = 110;
const double _monthChartHeight = 110;
const double _sixMonthChartHeight = 130;

/// Pen score thresholds for the Sleep bar colours, read off the export:
/// W/M green at 60 and above, light at 35 and below; 6M green at 70 and above.
/// Pending owner confirmation; the server serves no sleep band yet.
const double _sleepGoodMin = 60;
const double _sleepLowMax = 35;
const double _sixMonthGoodMin = 70;

/// Pen day-timeline heights.
const double _stripHeight = 26;
const double _partialStripHeight = 24;
const double _lightStripHeight = 9;

/// The Trends · Sleep body: Day, Stages partial, W, M and 6M.
class SleepTrendView extends StatelessWidget {
  const SleepTrendView({super.key, required this.controller});

  final TrendsController controller;

  @override
  Widget build(BuildContext context) {
    if (controller.period.value == TrendPeriod.day) {
      final day = controller.sleepDay.value;
      return day == null ? const SizedBox.shrink() : _day(context, day);
    }
    final trend = controller.sleepTrend.value;
    return trend == null
        ? const SizedBox.shrink()
        : _range(context, trend, controller.period.value);
  }

  Widget _day(BuildContext context, SleepDaySummary day) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _dayHero(context, day),
        _noteSlot(context, _sleepNote(day)),
        _timeline(context, day),
        _dayStats(context),
        if (day.stagesTruncated)
          Text(
            'Stage totals may be low.',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwRegular,
              color: context.td.mut,
            ),
          )
        else ...[
          _facts(context, day),
          _comparison(context, day),
        ],
      ],
    );
  }

  Widget _range(
    BuildContext context,
    SleepTrendSummary trend,
    TrendPeriod period,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _rangeHero(context, period),
        _noteSlot(context, _rangeNote(trend, period) ?? ''),
        _chartCard(context, trend, period),
        _rangeStats(context),
      ],
    );
  }

  Widget _dayHero(BuildContext context, SleepDaySummary day) {
    final td = context.td;
    final partial = day.stagesTruncated;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _caption(context, _dayHeading()),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: TdSize.sp3,
                children: [
                  Text(
                    controller.sleepScoreText,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsDisplay,
                      fontWeight: TdWeight.fwBold,
                      color: td.ink,
                      letterSpacing: -4,
                      height: 0.95,
                    ),
                  ),
                  Text(
                    '%',
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBody,
                      fontWeight: TdWeight.fwSemibold,
                      color: td.mut,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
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
                color: td.ink,
                borderRadius: BorderRadius.circular(TdSize.rPill),
              ),
              child: Text(
                controller.sleepTotalText,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBody,
                  fontWeight: TdWeight.fwSemibold,
                  color: td.card,
                ),
              ),
            ),
            Text(
              partial ? 'partial stages' : _efficiencyCaption(),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwRegular,
                color: partial ? td.acx : td.mut,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _timeline(BuildContext context, SleepDaySummary day) {
    final td = context.td;
    final partial = day.stagesTruncated;
    final height = partial ? _partialStripHeight : _stripHeight;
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
          _caption(context, 'SLEEP CYCLE'),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _timelineLabel(context, controller.sleepStartText),
              _timelineLabel(context, controller.sleepEndText),
            ],
          ),
          SizedBox(height: height, child: _strip(context, day, height)),
          if (partial)
            Text(
              'Strap sent part of the timeline.',
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwRegular,
                color: td.mut,
              ),
            ),
        ],
      ),
    );
  }

  Widget _strip(BuildContext context, SleepDaySummary day, double height) {
    final stages = _stageTotals(day.stages);
    if (stages.isEmpty) return const SizedBox.shrink();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: TdSize.sp2,
      children: [
        for (final (kind, minutes) in stages)
          Expanded(
            flex: minutes,
            child: Container(
              height: _stageHeight(kind, height),
              decoration: BoxDecoration(
                color: _stageColor(context, kind),
                borderRadius: BorderRadius.circular(TdSize.rBar),
              ),
            ),
          ),
      ],
    );
  }

  Widget _dayStats(BuildContext context) {
    return Row(
      spacing: TdSize.sp8,
      children: [
        _stat(context, 'LIGHT', controller.sleepLightText),
        _stat(context, 'REM', controller.sleepRemText),
        _stat(context, 'DEEP', controller.sleepDeepText),
        _stat(context, 'AWAKE', controller.sleepAwakeText),
      ],
    );
  }

  Widget _facts(BuildContext context, SleepDaySummary day) {
    final td = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _fact(context, 'In bed', controller.sleepInBedText),
          _fact(
            context,
            'Efficiency',
            _percent(controller.sleepEfficiencyText),
          ),
          _fact(context, 'Woke', _times(controller.sleepWokeText)),
          _fact(context, 'Naps', controller.sleepNapsText),
          _fact(context, 'Sleep stress', _sleepStressText(day)),
        ],
      ),
    );
  }

  Widget _fact(BuildContext context, String label, String value) {
    final td = context.td;
    return SizedBox(
      height: TdSize.sp22,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsSm,
              fontWeight: TdWeight.fwRegular,
              color: td.mut,
            ),
          ),
          const SizedBox(width: TdSize.sp8),
          const Spacer(),
          const SizedBox(width: TdSize.sp8),
          Text(
            value,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwBold,
              color: td.ink,
            ),
          ),
        ],
      ),
    );
  }

  Widget _comparison(BuildContext context, SleepDaySummary day) {
    final td = context.td;
    final value = controller.sleepVsPriorText;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          'vs prior 30 days',
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsCaption,
            fontWeight: TdWeight.fwRegular,
            color: td.mut,
          ),
        ),
        Text(
          value == '—' ? value : '${value}m asleep',
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsCaption,
            fontWeight: TdWeight.fwBold,
            color: td.acx,
          ),
        ),
      ],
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
                    controller.sleepTodayValueText,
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
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: TdSize.sp5,
          children: [
            Text(
              controller.sleepAverageText,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsDisplay,
                fontWeight: TdWeight.fwBold,
                color: td.ink,
                letterSpacing: -4,
                height: 0.95,
              ),
            ),
            Text(
              '%',
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsBody,
                fontWeight: TdWeight.fwSemibold,
                color: td.mut,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _chartCard(
    BuildContext context,
    SleepTrendSummary trend,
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
    SleepTrendSummary trend,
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
                      color: _barColor(context, trend, period, index),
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

  Widget _periodNav(BuildContext context, SleepTrendSummary trend) {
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
        _stat(context, 'ASLEEP', controller.sleepAverageAsleepText),
        _stat(
          context,
          'EFFICIENT',
          _percent(controller.sleepAverageEfficiencyText),
        ),
        _stat(context, 'SHORT', controller.sleepShortNightsText),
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

  Widget _timelineLabel(BuildContext context, String text) => Text(
    text,
    style: TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsCaption,
      fontWeight: TdWeight.fwRegular,
      color: context.td.mut,
    ),
  );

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

  String _efficiencyCaption() {
    final value = controller.sleepEfficiencyText;
    return value == '—' ? value : '$value% efficient';
  }

  String _sleepNote(SleepDaySummary day) {
    if (day.stagesTruncated) return 'timeline cut short';
    final wakes = day.wakeEvents;
    return wakes == null ? '' : 'woke $wakes times';
  }

  String? _rangeNote(SleepTrendSummary trend, TrendPeriod period) {
    if (period == TrendPeriod.week && trend.shortNights == 1) {
      return 'one short night';
    }
    return null;
  }

  String _averageCaption(TrendPeriod period) => switch (period) {
    TrendPeriod.day => '',
    TrendPeriod.week => 'AVERAGE · 7 DAYS',
    TrendPeriod.month => 'AVERAGE · 30 DAYS',
    TrendPeriod.sixMonths => 'AVERAGE · 6 MONTHS',
  };

  String _rangeLabel(SleepTrendSummary trend) {
    final format = DateFormat('MMM d');
    final from = format.format(dayKeyToDate(trend.fromDayKey)).toUpperCase();
    final to = format.format(dayKeyToDate(trend.toDayKey)).toUpperCase();
    return '$from – $to';
  }

  String _percent(String value) => value == '—' ? value : '$value%';

  String _times(String value) => value == '—' ? value : '$value times';

  String _sleepStressText(SleepDaySummary day) {
    final stress = day.sleepStress;
    if (!stress.hasData) return '—';
    return '${stress.highPercent}% · ${_zoneWord(stress.zone)}';
  }

  String _zoneWord(StressZone? zone) => switch (zone) {
    StressZone.low => 'low',
    StressZone.medium => 'medium',
    StressZone.high => 'high',
    null => '',
  };

  List<(SleepStageKind, int)> _stageTotals(List<SleepStagePoint> points) {
    const order = [
      SleepStageKind.light,
      SleepStageKind.rem,
      SleepStageKind.deep,
      SleepStageKind.awake,
    ];
    final minutes = <SleepStageKind, int>{};
    for (final point in points) {
      final value = point.end.difference(point.start).inMinutes;
      if (value <= 0) continue;
      final kind = point.kind;
      if (kind == SleepStageKind.unknown) continue;
      minutes[kind] = (minutes[kind] ?? 0) + value;
    }
    return [
      for (final kind in order)
        if ((minutes[kind] ?? 0) > 0) (kind, minutes[kind]!),
    ];
  }

  double _stageHeight(SleepStageKind kind, double height) => switch (kind) {
    SleepStageKind.light => _lightStripHeight,
    SleepStageKind.rem => height * 0.6,
    SleepStageKind.deep => height,
    SleepStageKind.awake => height,
    SleepStageKind.unknown => height,
  };

  Color _stageColor(BuildContext context, SleepStageKind kind) {
    final td = context.td;
    return switch (kind) {
      SleepStageKind.light => td.dl,
      SleepStageKind.rem => td.df,
      SleepStageKind.deep => td.dg,
      SleepStageKind.awake => td.ac,
      SleepStageKind.unknown => td.df,
    };
  }

  double _chartHeight(TrendPeriod period) => switch (period) {
    TrendPeriod.day => _weekChartHeight,
    TrendPeriod.week => _weekChartHeight,
    TrendPeriod.month => _monthChartHeight,
    TrendPeriod.sixMonths => _sixMonthChartHeight,
  };

  double _barGap(TrendPeriod period) => switch (period) {
    TrendPeriod.day => TdSize.sp3,
    TrendPeriod.week => TdSize.sp3,
    TrendPeriod.month => TdSize.sp3,
    TrendPeriod.sixMonths => TdSize.sp8,
  };

  Color _barColor(
    BuildContext context,
    SleepTrendSummary trend,
    TrendPeriod period,
    int index,
  ) {
    final td = context.td;
    if (index == trend.points.length - 1) return td.ac;
    final value = trend.points[index].value ?? 0;
    if (period == TrendPeriod.sixMonths) {
      return value >= _sixMonthGoodMin ? td.dg : td.df;
    }
    if (value >= _sleepGoodMin) return td.dg;
    if (value < _sleepLowMax) return td.dl;
    return td.df;
  }
}
