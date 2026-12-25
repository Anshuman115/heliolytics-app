// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/year_trend.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/modules/trends/views/trend_metric_parts.dart';
import 'package:heliolytics/modules/trends/views/trends_copy.dart';

/// The height the OpenPencil gives a hand note line, kept when the server has no
/// line so the chart below stays in place.
const double _noteSpace = 28;

/// The year frame's chart height, and the shorter one its saved copy frame
/// draws.
const double _yearChartHeight = 130;
const double _yearOfflineChartHeight = 100;

/// The saved copy frame dims its whole body.
const double _yearOfflineOpacity = 0.5;

/// The year chart's readiness domain, read from the OpenPencil bars: week 29's 35 px
/// bar is the 54 low and the 126 px bar is the 79 high.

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

/// The row id each metric's year notes use in their slots.
String _noteRow(TrendsMetric metric) => switch (metric) {
  TrendsMetric.sleep => 'trends-sleep',
  TrendsMetric.stress => 'trends-stress',
  TrendsMetric.hrv => 'trends-hrv',
  TrendsMetric.rhr => 'trends-rhr',
  _ => 'trends-recovery',
};

/// The Trends year frame (Y) of every metric the server serves a year trend
/// for: its Y view, sparse year, loading, failed and saved copy states.
class YearTrendView extends StatelessWidget {
  const YearTrendView({super.key, required this.controller});

  final TrendsController controller;

  @override
  Widget build(BuildContext context) {
    final state = controller.screenState;
    if (state == TrendsScreenState.yearLoading) {
      return _yearLoading(context);
    }
    if (state == TrendsScreenState.yearFailed) {
      return _yearFailed(context);
    }
    if (state == TrendsScreenState.yearOffline) {
      return _yearOffline(context);
    }
    return _yearContent(
      context,
      sparse: state == TrendsScreenState.sparseYear,
      note: controller.yearIsLatest
          ? controller.noteFor(_noteRow(controller.metric.value))
          : null,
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
    final metric = controller.metric.value;
    final caption = sparse
        ? TrendsCopy.yearSparseCaptionFor(
            metric,
            trend.weeksWithData,
            trend.totalWeeks,
          )
        : TrendsCopy.yearCaptionFor(metric);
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
              unit: TrendsCopy.yearUnit(metric),
              // Only the latest year ends today; a past year has no chip.
              todayValue: controller.yearIsLatest
                  ? controller.yearTodayValueText
                  : null,
            ),
            if (note == null)
              const SizedBox(height: _noteSpace)
            else
              TdHandNote(note, size: TdHandNoteSize.h3),
          ],
        ),
        _yearChartCard(context, trend, chartHeight),
        if (controller.yearHasCounts)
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
      pagedPeriod: true,
      onPreviousPeriod: controller.yearCanPrevious
          ? controller.showPreviousYear
          : null,
      onNextPeriod: controller.yearCanNext ? controller.showNextYear : null,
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

  List<double?> _yearBars(YearTrend trend, double chartHeight) {
    final domain = controller.yearDomain;
    return [
      for (final point in trend.points)
        point.avg == null
            ? _yearEmptyBar
            : ((point.avg! - domain.min) / (domain.max - domain.min)).clamp(
                    0.0,
                    1.0,
                  ) *
                  chartHeight,
    ];
  }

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
        TdCard(
          padding: const EdgeInsets.symmetric(
            vertical: TdSize.sp14,
            horizontal: TdSize.sp20,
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
                TrendCaption(
                  TrendsCopy.yearCaptionFor(controller.metric.value),
                ),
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
            TdCard(
              padding: const EdgeInsets.symmetric(
                vertical: TdSize.sp18,
                horizontal: TdSize.sp20,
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
}
