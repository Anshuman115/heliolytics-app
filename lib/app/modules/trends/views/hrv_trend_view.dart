// ignore_for_file: deprecated_member_use

import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trend_metric_parts.dart';

/// The height the Pen gives a hand note line, kept when the server has no
/// line so the chart below stays in place.
const double _noteSpace = 28;

/// The row ids the Trends HRV notes use in their slots.
const String _noteRow = 'trends-hrv';
const String _sdnnNoteRow = 'trends-hrv-sdnn';

/// The Trends · HRV body: the Day frame, the W, M and 6M frames, the no-minutes
/// frame and the HRV · SDNN measures row.
class HrvTrendView extends StatelessWidget {
  const HrvTrendView({super.key, required this.controller});

  final TrendsController controller;

  @override
  Widget build(BuildContext context) {
    if (controller.measuresVisible.value) return _measures(context);
    if (controller.period.value == TrendPeriod.day) return _day(context);
    return _range(context);
  }

  Widget _day(BuildContext context) {
    final day = controller.hrvDay.value;
    final note = controller.noteFor(_noteRow);
    final summaryOnly =
        controller.screenState == TrendsScreenState.daySummaryOnly;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TrendHero(
          caption: 'TODAY · AVERAGE',
          value: controller.hrvTodayText,
          unit: 'ms',
        ),
        if (!summaryOnly)
          TrendStats(
            tiles: [
              ('AVG', controller.hrvDayAverageText),
              ('MIN', controller.hrvDayMinText),
              ('MAX', controller.hrvDayMaxText),
              ('PTS', controller.hrvDayPointsText),
            ],
          ),
        if (summaryOnly) ...[
          _summaryOnly(context),
          const TdHandNote('summary only', size: TdHandNoteSize.h3),
        ] else ...[
          TrendChartCard(
            chart: TrendLineChart(
              points: day?.chart ?? const [],
              bandLow: controller.hrvBandLow,
              bandHigh: controller.hrvBandHigh,
              minY: 18,
              maxY: 69,
            ),
            chartHeight: 150,
            caption: 'Per minute · gaps stay unmeasured',
          ),
          if (note != null) TdHandNote(note, size: TdHandNoteSize.h3),
        ],
      ],
    );
  }

  Widget _summaryOnly(BuildContext context) {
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          const SizedBox(
            height: 90,
            child: TrendSkeletonBars(
              heights: trendNoMinutesBars,
              barWidth: 8,
            ),
          ),
          Text(
            'Daily summary only',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBodyLg,
              fontWeight: TdWeight.fwBold,
              color: td.ink,
            ),
          ),
          Text(
            'Minute samples were not recorded for this day.',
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
    final trend = controller.hrvTrend.value;
    final note = controller.noteFor(_noteRow);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TrendHero(
          caption: _averageCaption(controller.period.value),
          todayValue: controller.hrvRangeTodayText,
          value: controller.hrvRangeAverageText,
          unit: 'ms',
        ),
        if (note == null)
          const SizedBox(height: _noteSpace)
        else
          TdHandNote(note, size: TdHandNoteSize.h3),
        TrendChartCard(
          chart: TrendLineChart(
            points: _rangePoints(trend?.points ?? const []),
            bandLow: controller.hrvBandLow,
            bandHigh: controller.hrvBandHigh,
            minY: 18,
            maxY: 69,
          ),
          chartHeight: controller.period.value == TrendPeriod.month ? 126 : 130,
          gap: TdSize.sp10,
          periodLabel: trend == null
              ? ''
              : _rangeLabel(trend.fromDayKey, trend.toDayKey),
        ),
        TrendStats(
          tiles: [
            ('DAYS', controller.hrvRangeDaysText),
            ('MIN', controller.hrvRangeMinText),
            ('MAX', controller.hrvRangeMaxText),
          ],
        ),
      ],
    );
  }

  Widget _measures(BuildContext context) {
    final measure = controller.hrvMeasure.value;
    final data = controller.sdnn.value;
    if (controller.screenState == TrendsScreenState.sdnnNoData) {
      return _sdnnNoData(context, data);
    }
    final isSdnn = measure == HrvMeasure.sdnn;
    final week = controller.period.value == TrendPeriod.week;
    final note = controller.noteFor(isSdnn ? _sdnnNoteRow : _noteRow);
    final points = isSdnn
        ? (data?.points ?? const <TrendPoint>[])
        : (data?.rmssd.points ?? const <TrendPoint>[]);
    final bandLow = isSdnn
        ? (week ? data?.summary?.usualLow7Ms : data?.summary?.usualLow30Ms)
        : null;
    final bandHigh = isSdnn
        ? (week ? data?.summary?.usualHigh7Ms : data?.summary?.usualHigh30Ms)
        : null;
    final bandLabel = isSdnn
        ? 'Usual band · '
              '${week ? controller.sdnnUsualLow7Text : controller.sdnnUsualLow30Text}'
              '-'
              '${week ? controller.sdnnUsualHigh7Text : controller.sdnnUsualHigh30Text}'
              ' ms'
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _measurePills(context),
        TrendHero(
          caption: _averageCaption(controller.period.value),
          todayValue: isSdnn
              ? controller.sdnnTodayText
              : controller.rmssdTodayText,
          value: isSdnn
              ? (week ? controller.sdnnAvg7Text : controller.sdnnAvg30Text)
              : controller.rmssdAverageText,
          unit: 'ms',
        ),
        if (note != null)
          TdHandNote(note, size: TdHandNoteSize.h3)
        else if (week || controller.period.value == TrendPeriod.month)
          const SizedBox(height: _noteSpace),
        TrendChartCard(
          chart: TrendLineChart(
            points: _rangePoints(points),
            bandLow: bandLow,
            bandHigh: bandHigh,
            minY: 18,
            maxY: 69,
          ),
          chartHeight: week ? 130 : 126,
          gap: TdSize.sp10,
          periodLabel: data == null
              ? ''
              : _rangeLabel(data.fromDayKey, data.toDayKey),
          bandLabel: bandLabel,
        ),
        TrendStats(
          tiles: isSdnn
              ? [
                  (
                    'DAYS',
                    week ? controller.sdnnDays7Text : controller.sdnnDays30Text,
                  ),
                  (
                    'USUAL LOW',
                    week
                        ? controller.sdnnUsualLow7Text
                        : controller.sdnnUsualLow30Text,
                  ),
                  (
                    'USUAL HIGH',
                    week
                        ? controller.sdnnUsualHigh7Text
                        : controller.sdnnUsualHigh30Text,
                  ),
                ]
              : [
                  ('DAYS', controller.rmssdDaysText),
                  ('MIN', controller.rmssdMinText),
                  ('MAX', controller.rmssdMaxText),
                ],
        ),
      ],
    );
  }

  Widget _measurePills(BuildContext context) {
    final measure = controller.hrvMeasure.value;
    return Row(
      spacing: TdSize.sp8,
      children: [
        Expanded(
          child: TdPill(
            label: 'RMSSD',
            centered: true,
            tone: measure == HrvMeasure.rmssd ? PillTone.ink : PillTone.well,
            onTap: measure == HrvMeasure.rmssd
                ? null
                : () => controller.selectHrvMeasure(HrvMeasure.rmssd),
          ),
        ),
        Expanded(
          child: TdPill(
            label: 'SDNN',
            centered: true,
            tone: measure == HrvMeasure.sdnn ? PillTone.ink : PillTone.well,
            onTap: measure == HrvMeasure.sdnn
                ? null
                : () => controller.selectHrvMeasure(HrvMeasure.sdnn),
          ),
        ),
      ],
    );
  }

  Widget _sdnnNoData(BuildContext context, SdnnSummary? data) {
    final td = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _measurePills(context),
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                spacing: TdSize.sp8,
                children: [
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: TdSize.sp2,
                      children: [
                        const TrendCaption('SDNN · 30-DAY AVERAGE'),
                        Text(
                          '—',
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsDisplaySm,
                            fontWeight: TdWeight.fwBold,
                            color: td.dim,
                            height: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const TdPill(label: 'no data yet', tone: PillTone.well),
                ],
              ),
              TrendPeriodNav(
                label: data == null
                    ? ''
                    : _rangeLabel(data.fromDayKey, data.toDayKey),
              ),
            ],
          ),
        ),
        const TdHandNote('learning you', size: TdHandNoteSize.h3),
        DottedBorder(
          options: RoundedRectDottedBorderOptions(
            radius: const Radius.circular(TdSize.r22),
            strokeWidth: 1.5,
            color: td.dl,
            dashPattern: const [6, 6],
            padding: EdgeInsets.zero,
          ),
          child: SizedBox(
            height: 170,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: TdSize.sp8,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: TdSize.sp6,
                  children: [
                    for (var index = 0; index < 9; index++)
                      Container(
                        width: 18,
                        height: 3,
                        decoration: BoxDecoration(
                          color: td.df,
                          borderRadius: BorderRadius.circular(TdSize.rBar),
                        ),
                      ),
                  ],
                ),
                Text(
                  'No SDNN yet',
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBodyLg,
                    fontWeight: TdWeight.fwBold,
                    color: td.ink,
                  ),
                ),
                Text(
                  'A few nights will fill this.',
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwRegular,
                    color: td.mut,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<TrendChartPoint> _rangePoints(List<TrendPoint> points) => [
    for (var index = 0; index < points.length; index++)
      TrendChartPoint(x: index.toDouble(), value: points[index].value),
  ];

  String _averageCaption(TrendPeriod period) => switch (period) {
    TrendPeriod.day => '',
    TrendPeriod.week => 'AVERAGE · 7 DAYS',
    TrendPeriod.month => 'AVERAGE · 30 DAYS',
    TrendPeriod.sixMonths => 'AVERAGE · 6 MONTHS',
    TrendPeriod.year => 'AVERAGE · 6 MONTHS',
  };

  String _rangeLabel(String fromDayKey, String toDayKey) {
    final format = DateFormat('MMM d');
    final from = format.format(dayKeyToDate(fromDayKey)).toUpperCase();
    final to = format.format(dayKeyToDate(toDayKey)).toUpperCase();
    return '$from – $to';
  }
}

/// The HRV info sheet, drawn over the day frame with a scrim.
class HrvInfoSheet extends StatelessWidget {
  const HrvInfoSheet({
    super.key,
    required this.rangeText,
    required this.onClose,
  });

  final String rangeText;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onClose,
            child: ColoredBox(color: td.ink.withValues(alpha: 0.45)),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            width: double.infinity,
            height: 240,
            padding: const EdgeInsets.fromLTRB(
              TdSize.sp20,
              TdSize.sp10,
              TdSize.sp20,
              TdSize.sp20,
            ),
            decoration: BoxDecoration(
              color: td.card,
              borderRadius: BorderRadius.circular(TdSize.rCard),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: TdSize.sp10,
              children: [
                const SizedBox(
                  height: TdSize.sp8,
                  child: Center(child: TdGrabHandle()),
                ),
                Text(
                  'HRV',
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsH3,
                    fontWeight: TdWeight.fwBold,
                    color: td.ink,
                  ),
                ),
                Text(
                  'Measured during sleep and rest. '
                  'Compare to yourself, not others.',
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsLabel,
                    fontWeight: TdWeight.fwRegular,
                    color: td.mut,
                    height: 1.4,
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const TrendCaption('YOUR RANGE'),
                    Text(
                      rangeText,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsLabel,
                        fontWeight: TdWeight.fwBold,
                        color: td.ink,
                      ),
                    ),
                  ],
                ),
                TdButton(label: 'Got it', onPressed: onClose),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
