// ignore_for_file: deprecated_member_use

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/models/year_trend.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trend_metric_parts.dart';
import 'package:heliolytics/app/modules/trends/views/trends_copy.dart';

/// OpenPencil chart geometry. The token set has no chart sizes yet.
const double _weekChartHeight = 120;
const double _monthChartHeight = 110;
const double _sixMonthChartHeight = 130;

/// The height the OpenPencil gives a hand note line, kept when the server has no
/// line so the chart below stays in place.
const double _noteSpace = 28;

/// The row id the Trends Recovery notes use in their slots.
const String _noteRow = 'trends-recovery';

/// The year frame's chart height, and the shorter one its saved copy frame
/// draws.
const double _yearChartHeight = 130;
const double _yearOfflineChartHeight = 100;

/// The saved copy frame dims its whole body.
const double _yearOfflineOpacity = 0.5;

/// The year chart's readiness domain, read from the OpenPencil bars: week 29's 35 px
/// bar is the 54 low and the 126 px bar is the 79 high.
const double _yearValueMin = 44;
const double _yearValueMax = 80;

/// A week with no value keeps a short pale bar, as the sparse frame draws it.
const double _yearEmptyBar = 8;

/// The closing sentence's line box, as the OpenPencil draws it.
const double _yearFooterHeight = 17;

/// The loading frame's skeleton sizes, read from the OpenPencil geometry.
const double _yearSkeletonCaptionWidth = 130;
const double _yearSkeletonNumberWidth = 128;
const double _yearSkeletonNumberHeight = 58;
const double _yearSkeletonPendingHeight = 88;
const double _yearSkeletonPendingPill = 16;
const int _yearSkeletonPills = 11;

/// The skeleton bar heights of the year loading frame, 30 to 99.
const List<double> _yearSkeletonHeights = [
  30,
  59,
  88,
  47,
  76,
  35,
  64,
  93,
  52,
  81,
  40,
  69,
  98,
  57,
  86,
  45,
  74,
  33,
  62,
  91,
  50,
  79,
  38,
  67,
  96,
  55,
  84,
  43,
  72,
  31,
  60,
  89,
  48,
  77,
  36,
  65,
  94,
  53,
  82,
  41,
  70,
  99,
  58,
  87,
  46,
  75,
  34,
  63,
  92,
  51,
  80,
  39,
];

/// The baseline bar's readiness domain, read from the OpenPencil geometry: 78
/// fills 182 of 288 and 68 sits at 133 of 288, which is the 40 to 100 range.
const double _baselineMin = 40;
const double _baselineMax = 100;

/// The Trends · Recovery body: the Day frame and the W, M and 6M frames.
class RecoveryTrendView extends StatelessWidget {
  const RecoveryTrendView({super.key, required this.controller});

  final TrendsController controller;

  @override
  Widget build(BuildContext context) {
    if (controller.period.value == TrendPeriod.year) return _year(context);
    if (controller.period.value == TrendPeriod.day) {
      final day = controller.recoveryDay.value;
      return day == null ? const SizedBox.shrink() : _day(context, day);
    }
    final trend = controller.recoveryTrend.value;
    return trend == null
        ? const SizedBox.shrink()
        : _range(context, trend, controller.period.value);
  }

  Widget _day(BuildContext context, RecoveryDaySummary day) {
    final status = _statusText(day);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _dayHero(context, day),
        if (day.readiness != null)
          const TdHandNote('you today', size: TdHandNoteSize.h3),
        _contributors(context),
        _baseline(context, day),
        if (status != null) _status(context, status),
      ],
    );
  }

  Widget _range(
    BuildContext context,
    RecoveryTrendSummary trend,
    TrendPeriod period,
  ) {
    final note = controller.noteFor(_noteRow);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _rangeHero(context, period),
        if (note == null)
          const SizedBox(height: _noteSpace)
        else
          TdHandNote(note, size: TdHandNoteSize.h3),
        _chartCard(context, trend, period),
        _stats(context),
      ],
    );
  }

  // The Recovery year frame. Its five OpenPencil states are the Y view, the sparse
  // year, loading, failed and the saved copy.

  Widget _year(BuildContext context) {
    final state = controller.screenState;
    if (state == TrendsScreenState.recoveryYearLoading) {
      return _yearLoading(context);
    }
    if (state == TrendsScreenState.recoveryYearFailed) {
      return _yearFailed(context);
    }
    if (state == TrendsScreenState.recoveryYearOffline) {
      return _yearOffline(context);
    }
    return _yearContent(
      context,
      sparse: state == TrendsScreenState.recoverySparseYear,
      note: controller.noteFor(_noteRow),
    );
  }

  Widget _yearContent(
    BuildContext context, {
    required bool sparse,
    required String? note,
    double chartHeight = _yearChartHeight,
  }) {
    final trend = controller.yearTrend;
    if (trend == null) return const SizedBox.shrink();
    final caption = sparse
        ? TrendsCopy.yearSparseCaption(trend.weeksWithData, trend.totalWeeks)
        : TrendsCopy.yearCaption;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp2,
          children: [
            TrendHero(
              caption: caption,
              value: controller.yearAverageText,
              unit: '%',
              todayValue: controller.yearTodayValueText,
            ),
            if (note == null)
              const SizedBox(height: _noteSpace)
            else
              TdHandNote(note, size: TdHandNoteSize.h3),
          ],
        ),
        _yearChartCard(context, trend, chartHeight),
        TrendStats(
          large: true,
          tiles: [
            (TrendsCopy.goodWeeks, controller.yearGoodText),
            (TrendsCopy.fair, controller.yearFairText),
            (TrendsCopy.low, controller.yearLowText),
          ],
        ),
      ],
    );
  }

  Widget _yearChartCard(
    BuildContext context,
    YearTrend trend,
    double chartHeight,
  ) {
    final td = context.td;
    final sentence = _yearRangeSentence();
    return TrendChartCard(
      chart: TrendBarChart(
        values: _yearBars(trend, chartHeight),
        colors: _yearBarColors(context, trend),
        gap: TdSize.sp2,
        maxY: chartHeight,
      ),
      chartHeight: chartHeight,
      gap: TdSize.sp10,
      ticks: _yearTicks(context, trend),
      periodLabel: _yearRangeLabel(trend),
      footer: sentence == null
          ? null
          : SizedBox(
              height: _yearFooterHeight,
              child: Text(
                sentence,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwRegular,
                  color: td.mut,
                ),
              ),
            ),
    );
  }

  List<double?> _yearBars(YearTrend trend, double chartHeight) => [
    for (final point in trend.points)
      point.avg == null
          ? _yearEmptyBar
          : ((point.avg! - _yearValueMin) / (_yearValueMax - _yearValueMin))
                    .clamp(0.0, 1.0) *
                chartHeight,
  ];

  List<Color> _yearBarColors(BuildContext context, YearTrend trend) {
    final td = context.td;
    final top = trend.maxAverage;
    return [
      for (var index = 0; index < trend.points.length; index++)
        if (index == trend.points.length - 1)
          td.ac
        else if (trend.points[index].avg == null)
          td.dl
        else if (trend.points[index].avg == top)
          td.ink
        else
          td.df,
    ];
  }

  Widget _yearTicks(BuildContext context, YearTrend trend) {
    final td = context.td;
    return SizedBox(
      height: TdSize.sp13,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (final label in _yearTickLabels(trend))
            Text(
              label,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsXs,
                fontWeight: TdWeight.fwRegular,
                color: td.dim,
              ),
            ),
        ],
      ),
    );
  }

  /// The three quarter starts and the closing month, as the OpenPencil labels the
  /// year's axis.
  List<String> _yearTickLabels(YearTrend trend) {
    final from = dayKeyToDate(trend.fromDayKey);
    final to = dayKeyToDate(trend.toDayKey);
    final format = DateFormat('MMM');
    return [
      for (var quarter = 0; quarter < 4; quarter++)
        format.format(DateTime(from.year, from.month + quarter * 3)),
      format.format(to),
    ];
  }

  String _yearRangeLabel(YearTrend trend) {
    final format = DateFormat('MMM d');
    final from = format.format(dayKeyToDate(trend.fromDayKey)).toUpperCase();
    final to = format.format(dayKeyToDate(trend.toDayKey)).toUpperCase();
    return '$from – $to';
  }

  String? _yearRangeSentence() {
    final low = controller.yearMinText;
    final high = controller.yearMaxText;
    if (low == '—' || high == '—') return null;
    return TrendsCopy.yearRange(low, high);
  }

  Widget _yearLoading(BuildContext context) {
    final td = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp8,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: _yearSkeleton(
                context,
                width: _yearSkeletonCaptionWidth,
                height: TdSize.sp10,
                radius: TdSize.rPill,
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: _yearSkeleton(
                context,
                width: _yearSkeletonNumberWidth,
                height: _yearSkeletonNumberHeight,
                radius: TdSize.rXl,
              ),
            ),
          ],
        ),
        Container(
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
                height: _yearChartHeight,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    const count = 52;
                    final width =
                        (constraints.maxWidth - TdSize.sp2 * (count - 1)) /
                        count;
                    return TrendSkeletonBars(
                      heights: _yearSkeletonHeights,
                      barWidth: width,
                      gap: TdSize.sp2,
                    );
                  },
                ),
              ),
              Container(
                height: TdSize.sp10,
                decoration: BoxDecoration(
                  color: td.dl,
                  borderRadius: BorderRadius.circular(TdSize.rPill),
                ),
              ),
            ],
          ),
        ),
        Row(
          spacing: TdSize.sp8,
          children: [
            for (var index = 0; index < 3; index++)
              Expanded(
                child: Container(
                  height: TdSize.sp40 + TdSize.sp10,
                  decoration: BoxDecoration(
                    color: td.well,
                    borderRadius: BorderRadius.circular(TdSize.rTile),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _yearFailed(BuildContext context) {
    final td = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TdBanner(
          icon: TdIcons.triangleAlert,
          title: TrendsCopy.failedTitle,
          subtitle: TrendsCopy.failedSubtitle,
          actionLabel: TrendsCopy.retry,
          onAction: controller.retry,
          size: TdBannerSize.problem,
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp6,
              children: [
                const TrendCaption(TrendsCopy.yearCaption),
                SizedBox(
                  height: _yearSkeletonPendingHeight,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: TdSize.sp8,
                    children: [
                      _yearSkeleton(
                        context,
                        width: _yearSkeletonNumberWidth,
                        height: _yearSkeletonPendingPill,
                        radius: TdSize.rPill,
                      ),
                      _yearSkeleton(
                        context,
                        width: _yearSkeletonNumberWidth,
                        height: _yearSkeletonPendingPill,
                        radius: TdSize.rPill,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(
                vertical: TdSize.sp18,
                horizontal: TdSize.sp20,
              ),
              decoration: BoxDecoration(
                color: td.card,
                borderRadius: BorderRadius.circular(TdSize.rCard),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: TdSize.sp12,
                children: [
                  Row(
                    spacing: TdSize.sp4,
                    children: [
                      for (var index = 0; index < _yearSkeletonPills; index++)
                        Expanded(
                          child: Container(
                            height: TdSize.sp8,
                            decoration: BoxDecoration(
                              color: td.dl,
                              borderRadius: BorderRadius.circular(TdSize.rXs),
                            ),
                          ),
                        ),
                    ],
                  ),
                  Text(
                    TrendsCopy.nothingToShow,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsBody,
                      fontWeight: TdWeight.fwRegular,
                      color: td.mut,
                    ),
                  ),
                ],
              ),
            ),
            const Align(
              alignment: Alignment.centerRight,
              child: TdHandNote(TrendsCopy.checkConnection),
            ),
          ],
        ),
      ],
    );
  }

  Widget _yearOffline(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TdBanner(
          icon: TdIcons.wifiOff,
          title: TrendsCopy.offlineTitle,
          subtitle: TrendsCopy.offlineSubtitle(controller.savedCopyTime),
          actionLabel: TrendsCopy.retry,
          onAction: controller.retry,
          size: TdBannerSize.problem,
        ),
        Opacity(
          opacity: _yearOfflineOpacity,
          child: _yearContent(
            context,
            sparse: controller.yearSparse,
            note: TrendsCopy.savedCopy,
            chartHeight: _yearOfflineChartHeight,
          ),
        ),
      ],
    );
  }

  Widget _yearSkeleton(
    BuildContext context, {
    required double width,
    required double height,
    required double radius,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.td.dl,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }

  Widget _dayHero(BuildContext context, RecoveryDaySummary day) {
    final td = context.td;
    final verdict = day.verdict;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _caption(context, _dayHeading()),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: TdSize.sp3,
              children: [
                Text(
                  controller.recoveryValueText,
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
        if (verdict != null)
          TdVerdict(icon: TdIcons.arrowUpRight, label: verdict.label),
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
                    controller.recoveryTodayValueText,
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
              controller.recoveryAverageText,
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

  Widget _contributors(BuildContext context) {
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
        children: [
          _caption(context, 'CONTRIBUTORS'),
          _contributorRow(
            context,
            icon: TdIcons.heartPulse,
            label: 'HRV',
            value: _withUnit(controller.hrvValueText, 'ms'),
            delta: controller.hrvDeltaText,
          ),
          _contributorRow(
            context,
            icon: TdIcons.heart,
            label: 'Resting HR',
            value: _withUnit(controller.restingHrValueText, 'bpm'),
            delta: controller.restingHrDeltaText,
          ),
          _contributorRow(
            context,
            icon: TdIcons.wind,
            label: 'Breath',
            value: _withUnit(controller.breathValueText, 'rpm'),
            delta: controller.breathDeltaText,
          ),
          _contributorRow(
            context,
            icon: TdIcons.moon,
            label: 'Sleep',
            value: _withUnit(controller.sleepValueText, '%', space: false),
            delta: controller.sleepDeltaText,
          ),
        ],
      ),
    );
  }

  Widget _contributorRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    required String delta,
  }) {
    final td = context.td;
    return SizedBox(
      height: TdSize.sp32 + TdSize.sp1,
      child: Row(
        spacing: TdSize.sp9,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: TdSize.sp15, color: td.acx),
          Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsSm,
              fontWeight: TdWeight.fwRegular,
              color: td.mut,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwBold,
              color: td.ink,
            ),
          ),
          SizedBox(
            width: TdSize.sp40 + TdSize.sp4,
            child: Text(
              delta,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwBold,
                color: td.acx,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _baseline(BuildContext context, RecoveryDaySummary day) {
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
        spacing: TdSize.sp8,
        children: [
          _caption(context, '30-DAY BASELINE'),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _baselineAverageText(),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsSm,
                  fontWeight: TdWeight.fwRegular,
                  color: td.mut,
                ),
              ),
              Text(
                _baselineTodayText(),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsSm,
                  fontWeight: TdWeight.fwBold,
                  color: td.acx,
                ),
              ),
            ],
          ),
          _BaselineBar(readiness: day.readiness, baseline: day.baselineAverage),
        ],
      ),
    );
  }

  Widget _status(BuildContext context, String text) {
    final td = context.td;
    return Row(
      spacing: TdSize.sp6,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: TdSize.sp8,
          height: TdSize.sp8,
          decoration: BoxDecoration(shape: BoxShape.circle, color: td.dg),
        ),
        Text(
          text,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsCaption,
            fontWeight: TdWeight.fwRegular,
            color: td.mut,
          ),
        ),
      ],
    );
  }

  Widget _chartCard(
    BuildContext context,
    RecoveryTrendSummary trend,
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
    RecoveryTrendSummary trend,
    TrendPeriod period,
  ) {
    final points = trend.points;
    final maxIndex = _maxIndex(points);
    final gap = period == TrendPeriod.month ? TdSize.sp3 : TdSize.sp8;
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
                      color: _barColor(context, trend, period, index, maxIndex),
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

  Widget _periodNav(BuildContext context, RecoveryTrendSummary trend) {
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

  Widget _stats(BuildContext context) {
    return Row(
      spacing: TdSize.sp8,
      children: [
        _stat(context, 'GOOD', controller.recoveryGoodText),
        _stat(context, 'FAIR', controller.recoveryFairText),
        _stat(context, 'LOW', controller.recoveryLowText),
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

  String _averageCaption(TrendPeriod period) => switch (period) {
    TrendPeriod.day => '',
    TrendPeriod.week => 'AVERAGE · 7 DAYS',
    TrendPeriod.month => 'AVERAGE · 30 DAYS',
    TrendPeriod.sixMonths => 'AVERAGE · 6 MONTHS',
    TrendPeriod.year => TrendsCopy.yearCaption,
  };

  String _rangeLabel(RecoveryTrendSummary trend) {
    final format = DateFormat('MMM d');
    final from = format.format(dayKeyToDate(trend.fromDayKey)).toUpperCase();
    final to = format.format(dayKeyToDate(trend.toDayKey)).toUpperCase();
    return '$from – $to';
  }

  String? _statusText(RecoveryDaySummary day) => switch (day.status) {
    ReadinessStatus.scored =>
      'Scored over ${day.nightsScored ?? '—'} nights · '
          '${day.flags.isEmpty ? 'no flags' : day.flags.join(', ')}',
    ReadinessStatus.calibrating =>
      'Calibrating · ${day.baselineNights} of 14 nights',
    ReadinessStatus.noBaseline => 'No usable HRV baseline yet',
    ReadinessStatus.noData => 'No overnight HRV data',
    null => null,
  };

  String _baselineAverageText() {
    final value = controller.recoveryBaselineText;
    return value == '—' ? value : '$value avg';
  }

  String _baselineTodayText() {
    final value = controller.recoveryValueText;
    return value == '—' ? value : '$value today';
  }

  String _withUnit(String value, String unit, {bool space = true}) =>
      value == '—' ? value : '$value${space ? ' ' : ''}$unit';

  double _chartHeight(TrendPeriod period) => switch (period) {
    TrendPeriod.day => _weekChartHeight,
    TrendPeriod.week => _weekChartHeight,
    TrendPeriod.month => _monthChartHeight,
    TrendPeriod.sixMonths => _sixMonthChartHeight,
    TrendPeriod.year => _yearChartHeight,
  };

  int _maxIndex(List<TrendPoint> points) {
    var maxIndex = -1;
    var maxValue = double.negativeInfinity;
    for (var index = 0; index < points.length; index++) {
      final value = points[index].value;
      if (value != null && value > maxValue) {
        maxValue = value;
        maxIndex = index;
      }
    }
    return maxIndex;
  }

  Color _barColor(
    BuildContext context,
    RecoveryTrendSummary trend,
    TrendPeriod period,
    int index,
    int maxIndex,
  ) {
    final td = context.td;
    if (index == trend.points.length - 1) return td.ac;
    if (period == TrendPeriod.sixMonths) {
      return index == maxIndex ? td.dg : td.df;
    }
    final band = index < trend.bands.length ? trend.bands[index] : null;
    return switch (band) {
      ReadinessBand.good => td.dg,
      ReadinessBand.fair => td.df,
      ReadinessBand.low => td.dl,
      null => td.df,
    };
  }
}

class _BaselineBar extends StatelessWidget {
  const _BaselineBar({required this.readiness, required this.baseline});

  final int? readiness;
  final double? baseline;

  double _baselineFraction(num value) =>
      ((value - _baselineMin) / (_baselineMax - _baselineMin)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: TdSize.sp16,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final fill = readiness == null
              ? 0.0
              : (width * _baselineFraction(readiness!)).clamp(0.0, width);
          final tick = baseline == null
              ? null
              : (width * _baselineFraction(baseline!)).clamp(0.0, width);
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
              if (tick != null)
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
    );
  }
}
