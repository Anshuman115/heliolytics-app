// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/strap_parts_card.dart';
import 'package:heliolytics/core/widgets/strap_parts_copy.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/modules/trends/views/trend_metric_parts.dart';
import 'package:heliolytics/modules/trends/views/trend_plots.dart';
import 'package:heliolytics/modules/trends/views/trends_copy.dart';

/// OpenPencil chart geometry. The token set has no chart sizes yet.
const double _weekChartHeight = 120;
const double _monthChartHeight = 110;
const double _sixMonthChartHeight = 130;

/// The height the OpenPencil gives a hand note line, kept when the server has no
/// line so the chart below stays in place.
const double _noteSpace = 28;

/// The row id the Trends Recovery notes use in their slots.
const String _noteRow = 'trends-recovery';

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
        if (day.readiness != null && controller.isToday)
          const TdHandNote('you today', size: TdHandNoteSize.h3),
        if (day.strapReadiness case final strap?)
          StrapPartsCard(readiness: strap),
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
        TrendHero(
          caption: _averageCaption(period),
          value: controller.recoveryAverageText,
          unit: '%',
          todayValue: controller.isToday
              ? controller.recoveryTodayValueText
              : null,
        ),
        if (note == null)
          const SizedBox(height: _noteSpace)
        else
          TdHandNote(note, size: TdHandNoteSize.h3),
        _chartCard(context, trend, period),
        TrendStats(
          tiles: [
            ('GOOD', controller.recoveryGoodText),
            ('FAIR', controller.recoveryFairText),
            ('LOW', controller.recoveryLowText),
          ],
        ),
      ],
    );
  }

  Widget _dayHero(BuildContext context, RecoveryDaySummary day) {
    final td = context.td;
    final verdict = day.verdict;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: TdSize.sp8,
      runSpacing: TdSize.sp8,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _caption(context, _dayHeading()),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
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
            ),
          ],
        ),
        if (verdict != null)
          TdVerdict(icon: TdVerdict.arrowFor(verdict), label: verdict.label),
      ],
    );
  }

  Widget _baseline(BuildContext context, RecoveryDaySummary day) {
    final td = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp14,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          _caption(context, '30-DAY BASELINE'),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: TdSize.sp8,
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
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwRegular,
              color: td.mut,
            ),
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
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      child: TrendRangeBars(
        metric: TrendsCopy.metricLabel(TrendsMetric.recovery),
        unit: '%',
        values: [for (final point in trend.points) point.value],
        colors: _barColors(context.td, trend, period),
        fromDayKey: trend.fromDayKey,
        toDayKey: trend.toDayKey,
        height: _chartHeight(period),
        gap: period == TrendPeriod.month ? TdSize.sp3 : TdSize.sp8,
        maxY: 100,
        months: period == TrendPeriod.sixMonths,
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

  String? _statusText(RecoveryDaySummary day) => switch (day.status) {
    ReadinessStatus.scored => [
      day.nightsScored == null
          ? 'Scored'
          : TrendsCopy.nightsScored(day.nightsScored!),
      for (final part in day.strapReadiness?.holdingBack ?? const <String>[])
        ?StrapPartsCopy.holdingBack(part),
    ].join(' · '),
    ReadinessStatus.noData => TrendsCopy.noStrapScore,
    null => null,
  };

  String _baselineAverageText() {
    final value = controller.recoveryBaselineText;
    return value == '—' ? value : '$value avg';
  }

  String _baselineTodayText() {
    final value = controller.recoveryValueText;
    if (value == '—') return value;
    return controller.isToday ? '$value today' : '$value this day';
  }

  double _chartHeight(TrendPeriod period) => switch (period) {
    TrendPeriod.day => _weekChartHeight,
    TrendPeriod.week => _weekChartHeight,
    TrendPeriod.month => _monthChartHeight,
    TrendPeriod.sixMonths || TrendPeriod.year => _sixMonthChartHeight,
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

  List<Color> _barColors(
    TdColors td,
    RecoveryTrendSummary trend,
    TrendPeriod period,
  ) {
    final maxIndex = _maxIndex(trend.points);
    return [
      for (var index = 0; index < trend.points.length; index++)
        if (index == trend.points.length - 1)
          td.ac
        else if (period == TrendPeriod.sixMonths)
          index == maxIndex ? td.dg : td.df
        else
          switch (index < trend.bands.length ? trend.bands[index] : null) {
            ReadinessBand.good => td.dg,
            ReadinessBand.fair || null => td.df,
            ReadinessBand.low => td.dl,
          },
    ];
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
