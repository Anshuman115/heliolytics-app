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
import 'package:heliolytics/modules/trends/views/trends_copy.dart';
import 'package:heliolytics/modules/trends/views/trend_metric_parts.dart';
import 'package:heliolytics/modules/trends/views/trend_plots.dart';

/// The bar chart height the Load W, M and 6M frames draw.
const double _chartHeight = 112;

/// The bar gap of the W and 6M frames; the 30 bars of the M frame sit closer.
const double _rangeBarGap = TdSize.sp6;
const double _monthBarGap = TdSize.sp3;

/// The load under which the OpenPencil frames draw a bar pale; the rest are ink and
/// today's bar takes the accent.
const double _lightBarUnder = 4;

/// The row id the Trends Load notes use in their slots.
const String _noteRow = 'trends-load';

/// The Trends · Load body: the Day frame and the W, M and 6M frames.
class LoadTrendView extends StatelessWidget {
  const LoadTrendView({super.key, required this.controller});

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
    final day = controller.loadDay.value;
    final band = trendBand(BandedMetric.load, day?.metric.value);
    final note = controller.noteFor(_noteRow);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TrendDayValueCard(
          caption: 'TRAINING LOAD · ${TrendsCopy.dayName(controller)}',
          value: controller.loadValueText,
          statusWord: band == null ? null : _bandWord(band),
        ),
        TrendMonthCompareCard(
          delta: controller.loadDeltaText,
          unit: 'TRIMP',
          note: TrendsCopy.monthComparison(day?.metric.delta, decimals: 1),
        ),
        TrendRowsCard(
          caption: TrendsCopy.dayName(controller),
          divided: true,
          rows: [
            ('TRIMP', controller.loadValueText),
            ('Steps', controller.loadStepsText),
            ('Zones 1-3', controller.loadZones1to3Text),
            ('Zones 4-5', controller.loadZones4to5Text),
          ],
        ),
        if (note != null) TdHandNote(note),
      ],
    );
  }

  Widget _range(BuildContext context) {
    final trend = controller.loadTrend.value;
    final period = controller.period.value;
    final sixMonths = period == TrendPeriod.sixMonths;
    final note = controller.noteFor(_noteRow);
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
              TrendCardHero(
                caption: sixMonths
                    ? 'TRAINING LOAD ·\n6-MONTH AVG'
                    : 'TRAINING LOAD · ${_periodWord(period)}',
                value: controller.loadRangeAverageText,
                trailing: trend == null
                    ? null
                    : TrendLatestChip(
                        label: TrendsCopy.dayName(controller),
                        value: controller.loadRangeTodayText,
                      ),
              ),
              TrendPeriodNav(label: trend == null ? '' : _rangeLabel(trend)),
              TrendRangeBars(
                metric: TrendsCopy.metricLabel(TrendsMetric.load),
                unit: '',
                values: [
                  for (final point in trend?.points ?? const <TrendPoint>[])
                    point.value,
                ],
                colors: _barColors(context, trend, sixMonths),
                fromDayKey: trend?.fromDayKey,
                toDayKey: trend?.toDayKey,
                height: _chartHeight,
                gap: period == TrendPeriod.month ? _monthBarGap : _rangeBarGap,
                format: trendOneDecimal,
                months: sixMonths,
              ),
            ],
          ),
        ),
        TrendBandTiles(
          large: true,
          counts: controller.bandCounts,
          labels: const ['Hard', 'Steady', 'Easy'],
        ),
        TrendDotsCard(
          title: switch (period) {
            TrendPeriod.week => 'THE WEEK IN DOTS',
            TrendPeriod.month => 'THE MONTH IN DOTS',
            _ => '6 MONTHS IN DOTS',
          },
          chipWord: 'steady',
          chipBand: TrendBand.fair,
          dots: controller.dots,
          perRow: sixMonths ? 10 : null,
          rowGap: sixMonths ? TdSize.sp8 : null,
        ),
        if (note != null) TdHandNote(note),
      ],
    );
  }

  List<Color> _barColors(
    BuildContext context,
    MetricTrendSummary? trend,
    bool sixMonths,
  ) {
    final td = context.td;
    if (sixMonths) return trendSixMonthBarColors(td, controller.dots);
    final points = trend?.points ?? const <TrendPoint>[];
    return [
      for (var index = 0; index < points.length; index++)
        index == points.length - 1
            ? td.ac
            : switch (points[index].value) {
                final value? when value > 0 && value < _lightBarUnder => td.dl,
                _ => td.dg,
              },
    ];
  }

  String _periodWord(TrendPeriod period) => switch (period) {
    TrendPeriod.week => '7-DAY AVG',
    TrendPeriod.month => '30-DAY AVG',
    TrendPeriod.sixMonths => '6-MONTH AVG',
    TrendPeriod.year => '6-MONTH AVG',
    TrendPeriod.day => TrendsCopy.dayName(controller),
  };

  String _bandWord(TrendBand band) => switch (band) {
    TrendBand.good => 'hard',
    TrendBand.fair => 'steady',
    TrendBand.low => 'easy',
  };

  String _rangeLabel(MetricTrendSummary trend) =>
      '${TrendsCopy.axisDate(trend.fromDayKey)} – '
      '${TrendsCopy.axisDate(trend.toDayKey)}';
}
