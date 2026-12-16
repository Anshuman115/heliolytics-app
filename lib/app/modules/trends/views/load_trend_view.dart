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
        _card(
          context,
          TrendCardHero(
            caption: 'TRAINING LOAD · ${TrendsCopy.dayName(controller)}',
            value: controller.loadValueText,
            trailing: _verdict(context, band),
          ),
        ),
        _compare(context, day?.metric.delta),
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

  Widget _verdict(BuildContext context, TrendBand? band) {
    final td = context.td;
    return Column(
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
        if (band != null)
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
              _bandWord(band),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwBold,
                color: td.onac,
              ),
            ),
          ),
      ],
    );
  }

  Widget _compare(BuildContext context, double? delta) {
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
                controller.loadDeltaText,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsNum30,
                  fontWeight: TdWeight.fwBold,
                  color: td.ink,
                  height: 1,
                ),
              ),
              Text(
                'TRIMP',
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
            _monthWord(delta),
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
    final trend = controller.loadTrend.value;
    final period = controller.period.value;
    final sixMonths = period == TrendPeriod.sixMonths;
    final note = controller.noteFor(_noteRow);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp4,
      children: [
        _card(
          context,
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp6,
            children: [
              TrendCardHero(
                caption: sixMonths
                    ? 'TRAINING LOAD ·\n6-MONTH AVG'
                    : 'TRAINING LOAD · ${_periodWord(period)}',
                value: controller.loadRangeAverageText,
                captionLines: sixMonths ? 2 : 1,
                trailing: _todayChip(context),
              ),
              TrendPeriodNav(label: trend == null ? '' : _rangeLabel(trend)),
              SizedBox(
                height: _chartHeight,
                child: TrendBarChart(
                  values: [
                    for (final point in trend?.points ?? const <TrendPoint>[])
                      point.value,
                  ],
                  colors: _barColors(context, trend, sixMonths),
                  gap: period == TrendPeriod.month
                      ? _monthBarGap
                      : _rangeBarGap,
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _AxisText(
                    trend == null
                        ? ''
                        : sixMonths
                        ? _monthName(trend.fromDayKey)
                        : _shortDate(trend.fromDayKey),
                  ),
                  _AxisText(
                    trend == null
                        ? ''
                        : sixMonths
                        ? _monthName(trend.toDayKey)
                        : _shortDate(trend.toDayKey),
                  ),
                ],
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

  Widget _todayChip(BuildContext context) {
    final td = context.td;
    return Container(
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
            controller.loadRangeTodayText,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsHand,
              fontWeight: TdWeight.fwBold,
              color: td.onac,
            ),
          ),
        ],
      ),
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
            : (points[index].value ?? 0) < _lightBarUnder
            ? td.dl
            : td.dg,
    ];
  }

  Widget _card(BuildContext context, Widget child) {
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
      child: child,
    );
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

  String _monthWord(double? delta) {
    if (delta == null) return '—';
    return delta >= 0 ? 'above your month' : 'below your month';
  }

  String _dayLabel(String dayKey) {
    final date = DateFormat('EEE d MMM').format(dayKeyToDate(dayKey));
    return '‹ ${date.toUpperCase()} ›';
  }

  String _shortDate(String dayKey) =>
      DateFormat('d MMM').format(dayKeyToDate(dayKey));

  String _monthName(String dayKey) =>
      DateFormat('MMM').format(dayKeyToDate(dayKey));

  String _rangeLabel(MetricTrendSummary trend) =>
      '${_shortDate(trend.fromDayKey)} – ${_shortDate(trend.toDayKey)}';
}

/// The small caption text at the ends of a series axis.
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
