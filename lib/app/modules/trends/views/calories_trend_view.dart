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

/// The row id the Trends Calories note slots use.
const String _noteRow = 'trends-calories';

/// The OpenPencil's fixed note under every range frame.
const String _rangeNote = 'workouts only';

/// The OpenPencil's line under the workout total, which compares it with the month.
const String _monthCompareNote = 'above your month';

/// The Trends · Calories body: the Day frame and the W, M and 6M frames.
class CaloriesTrendView extends StatelessWidget {
  const CaloriesTrendView({super.key, required this.controller});

  final TrendsController controller;

  @override
  Widget build(BuildContext context) {
    return switch (controller.period.value) {
      TrendPeriod.day => _day(context),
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
        _dayCard(context, day != null),
        _compareCard(context),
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

  Widget _dayCard(BuildContext context, bool loaded) {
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
      child: TrendCardHero(
        caption: 'WORKOUT KCAL · ${TrendsCopy.dayName(controller)}',
        value: controller.caloriesValueText,
        unit: 'kcal',
        trailing: Column(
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
            if (loaded)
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
                  '${controller.caloriesSessionsText} sessions',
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
      ),
    );
  }

  Widget _compareCard(BuildContext context) {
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp6,
            children: [
              Text(
                controller.caloriesDeltaText,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsNum30,
                  fontWeight: TdWeight.fwBold,
                  color: td.ink,
                  height: 1,
                ),
              ),
              Text(
                'kcal',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsLabel,
                  fontWeight: TdWeight.fwRegular,
                  color: td.mut,
                ),
              ),
            ],
          ),
          Text(
            _monthCompareNote,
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

  Widget _range(BuildContext context) {
    final td = context.td;
    final trend = controller.caloriesTrend.value;
    final sixMonths = controller.period.value == TrendPeriod.sixMonths;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp4,
      children: [
        Container(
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
              _rangeHero(context, trend, sixMonths),
              _rangeNav(context, trend),
              SizedBox(
                height: 112,
                child: _barChart(context, trend, sixMonths),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _AxisText(
                    trend == null ? '' : _axisDate(trend.fromDayKey, sixMonths),
                  ),
                  _AxisText(
                    trend == null ? '' : _axisDate(trend.toDayKey, sixMonths),
                  ),
                ],
              ),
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

  Widget _rangeHero(
    BuildContext context,
    MetricTrendSummary? trend,
    bool sixMonths,
  ) {
    final td = context.td;
    return TrendCardHero(
      caption: switch (controller.period.value) {
        TrendPeriod.sixMonths => 'WORKOUT KCAL ·\n6-MONTH AVG',
        TrendPeriod.year => 'WORKOUT KCAL ·\n6-MONTH AVG',
        TrendPeriod.month => 'WORKOUT KCAL · 30-DAY AVG',
        _ => 'WORKOUT KCAL · 7-DAY AVG',
      },
      captionLines: sixMonths ? 2 : 1,
      value: controller.caloriesRangeAverageText,
      unit: 'kcal',
      trailing: trend == null
          ? null
          : Container(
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
                    controller.caloriesRangeTodayText,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsHand,
                      fontWeight: TdWeight.fwBold,
                      color: td.onac,
                      height: 1,
                    ),
                  ),
                ],
              ),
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
    return TrendBarChart(
      values: values,
      colors: sixMonths
          ? trendSixMonthBarColors(td, controller.dots)
          : [
              for (var index = 0; index < values.length; index++)
                index == values.length - 1
                    ? td.ac
                    : trendBand(BandedMetric.calories, values[index]) ==
                          TrendBand.low
                    ? td.dl
                    : td.dg,
            ],
      gap: controller.period.value == TrendPeriod.month
          ? TdSize.sp3
          : TdSize.sp6,
    );
  }

  Widget _rangeNav(BuildContext context, MetricTrendSummary? trend) {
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
            trend == null ? '' : _rangeLabel(trend),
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

  /// The bars of a range frame: one day per bar for W and M, and one fifteen
  /// day mean per bar for 6M. A missing workout day counts as 0.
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
      sum += days[index] ?? 0;
      count++;
    }
    return count == 0 ? null : sum / count;
  }

  String _dayLabel(String dayKey) {
    final date = DateFormat('EEE d MMM').format(dayKeyToDate(dayKey));
    return '‹ ${date.toUpperCase()} ›';
  }

  String _shortDate(String dayKey) =>
      DateFormat('d MMM').format(dayKeyToDate(dayKey));

  String _rangeLabel(MetricTrendSummary trend) =>
      '${_shortDate(trend.fromDayKey)} – ${_shortDate(trend.toDayKey)}';

  String _axisDate(String dayKey, bool sixMonths) {
    final date = dayKeyToDate(dayKey);
    return sixMonths ? DateFormat('MMM').format(date) : _shortDate(dayKey);
  }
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
