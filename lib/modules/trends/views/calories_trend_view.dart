// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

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

/// The row id the Trends Calories note slots use.
const String _noteRow = 'trends-calories';

/// The OpenPencil's fixed note under every range frame.
const String _rangeNote = 'workouts only';

/// The Trends · Calories body: the Day frame and the W, M and 6M frames.
class CaloriesTrendView extends StatelessWidget {
  const CaloriesTrendView({super.key, required this.controller});

  final TrendsController controller;

  @override
  Widget build(BuildContext context) {
    return switch (controller.period.value) {
      TrendPeriod.day => Obx(() => _day(context)),
      TrendPeriod.week ||
      TrendPeriod.month ||
      TrendPeriod.sixMonths => _range(context),
      TrendPeriod.year => _range(context),
    };
  }

  Widget _day(BuildContext context) {
    final day = controller.caloriesDay.value;
    final note = controller.noteFor(_noteRow);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TrendDayValueCard(
          caption: 'WORKOUT KCAL · ${TrendsCopy.dayName(controller)}',
          value: controller.caloriesValueText,
          unit: 'kcal',
          statusWord: day?.metric.value == null
              ? null
              : '${controller.caloriesSessionsText} sessions',
        ),
        TrendMonthCompareCard(
          delta: controller.caloriesDeltaText,
          unit: 'kcal',
          note: TrendsCopy.monthComparison(day?.metric.delta, decimals: 0),
        ),
        TrendRowsCard(
          caption: TrendsCopy.dayName(controller),
          divided: true,
          rows: [
            for (final row in controller.caloriesWorkoutRows)
              (row.name, '${row.value} kcal'),
            ('Day total', '${controller.caloriesDayTotalText} kcal'),
          ],
        ),
        if (note != null) TdHandNote(note),
      ],
    );
  }

  Widget _range(BuildContext context) {
    final trend = controller.caloriesTrend.value;
    final sixMonths = controller.period.value == TrendPeriod.sixMonths;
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
              _rangeHero(trend),
              TrendPeriodNav(label: trend == null ? '' : _rangeLabel(trend)),
              _barChart(context, trend, sixMonths),
            ],
          ),
        ),
        TrendBandTiles(
          large: true,
          counts: controller.bandCounts,
          labels: const ['500 +', '300-500', '< 300'],
        ),
        TrendDotsCard(
          title: switch (controller.period.value) {
            TrendPeriod.sixMonths => '6 MONTHS IN DOTS',
            TrendPeriod.year => '6 MONTHS IN DOTS',
            TrendPeriod.month => 'THE MONTH IN DOTS',
            _ => 'THE WEEK IN DOTS',
          },
          chipWord: sixMonths ? 'big' : 'big days',
          chipBand: TrendBand.good,
          dots: controller.dots,
          perRow: sixMonths ? 10 : null,
          rowGap: sixMonths ? TdSize.sp8 : null,
        ),
        const TdHandNote(_rangeNote),
      ],
    );
  }

  Widget _rangeHero(MetricTrendSummary? trend) {
    return TrendCardHero(
      caption: switch (controller.period.value) {
        TrendPeriod.sixMonths => 'WORKOUT KCAL ·\n6-MONTH AVG',
        TrendPeriod.year => 'WORKOUT KCAL ·\n6-MONTH AVG',
        TrendPeriod.month => 'WORKOUT KCAL · 30-DAY AVG',
        _ => 'WORKOUT KCAL · 7-DAY AVG',
      },
      value: controller.caloriesRangeAverageText,
      unit: 'kcal',
      trailing: trend == null
          ? null
          : TrendLatestChip(
              label: TrendsCopy.dayName(controller),
              value: controller.caloriesRangeTodayText,
            ),
    );
  }

  /// One bar per day for W and M, one fifteen-day mean per bar for 6M. The
  /// month draws thirty bars closer together, as the OpenPencil frame does.
  Widget _barChart(
    BuildContext context,
    MetricTrendSummary? trend,
    bool sixMonths,
  ) {
    final td = context.td;
    final values = _barValues(trend, sixMonths);
    return TrendRangeBars(
      metric: TrendsCopy.metricLabel(TrendsMetric.calories),
      unit: 'kcal',
      fromDayKey: trend?.fromDayKey,
      toDayKey: trend?.toDayKey,
      height: 112,
      months: sixMonths,
      values: values,
      colors: sixMonths
          ? trendSixMonthBarColors(td, controller.dots)
          : [
              for (var index = 0; index < values.length; index++)
                index == values.length - 1
                    ? td.ac
                    : values[index] != 0 &&
                          trendBand(BandedMetric.calories, values[index]) ==
                              TrendBand.low
                    ? td.dl
                    : td.dg,
            ],
      gap: controller.period.value == TrendPeriod.month
          ? TdSize.sp3
          : TdSize.sp6,
    );
  }

  /// The bars of a range frame: one day per bar for W and M, and one fifteen
  /// day mean per bar for 6M. A day without a value keeps its place empty.
  List<double?> _barValues(MetricTrendSummary? trend, bool sixMonths) {
    final days = trend?.dailyValues ?? const <double?>[];
    if (!sixMonths) return days;
    return [
      for (var bucket = 0; bucket < 12; bucket++)
        _bucketMean(days, bucket * 15, 15),
    ];
  }

  double? _bucketMean(List<double?> days, int start, int length) {
    var sum = 0.0;
    var count = 0;
    for (var index = start; index < start + length; index++) {
      if (index >= days.length) break;
      final value = days[index];
      if (value == null) continue;
      sum += value;
      count++;
    }
    return count == 0 ? null : sum / count;
  }

  String _rangeLabel(MetricTrendSummary trend) =>
      '${TrendsCopy.axisDate(trend.fromDayKey)} – '
      '${TrendsCopy.axisDate(trend.toDayKey)}';
}
