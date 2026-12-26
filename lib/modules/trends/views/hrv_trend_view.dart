// ignore_for_file: deprecated_member_use

import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/modules/trends/views/trends_copy.dart';
import 'package:heliolytics/modules/trends/views/trend_metric_parts.dart';
import 'package:heliolytics/modules/trends/views/trend_plots.dart';

/// The height the OpenPencil gives a hand note line, kept when the server has no
/// line so the chart below stays in place.
const double _noteSpace = 28;

/// The row ids the Trends HRV notes use in their slots.
const String _noteRow = 'trends-hrv';
const String _sdnnNoteRow = 'trends-hrv-sdnn';

/// The OpenPencil's HRV y frame. It holds while every reading and the usual band
/// sit inside it, and grows on the side one does not.
const double _frameMinY = 18;
const double _frameMaxY = 69;

TrendRangeLine _rangeLine({
  required String metric,
  required List<TrendPoint> points,
  required String? fromDayKey,
  required String? toDayKey,
  required double height,
  double? bandLow,
  double? bandHigh,
}) => TrendRangeLine(
  metric: metric,
  unit: 'ms',
  points: points,
  fromDayKey: fromDayKey,
  toDayKey: toDayKey,
  height: height,
  bandLow: bandLow,
  bandHigh: bandHigh,
  minY: _frameMinY,
  maxY: _frameMaxY,
);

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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TrendHero(
          caption: '${TrendsCopy.dayName(controller)} · AVERAGE',
          value: controller.hrvTodayText,
          unit: 'ms',
        ),
        TrendStats(
          tiles: [
            ('AVG', controller.hrvDayAverageText),
            ('MIN', controller.hrvDayMinText),
            ('MAX', controller.hrvDayMaxText),
            ('PTS', controller.hrvDayPointsText),
          ],
        ),
        TrendChartCard(
          chart: TrendDayLine(
            metric: TrendsCopy.metricLabel(TrendsMetric.hrv),
            unit: 'ms',
            points: day?.chart ?? const [],
            height: 150,
            bandLow: controller.hrvBandLow,
            bandHigh: controller.hrvBandHigh,
            minY: _frameMinY,
            maxY: _frameMaxY,
          ),
          bandLabel: switch ((controller.hrvBandLow, controller.hrvBandHigh)) {
            (final low?, final high?) => TrendsCopy.usualBand(
              trendWhole(low),
              trendWhole(high),
              'ms',
            ),
            _ => null,
          },
          footer: Text(
            'Per minute · gaps stay unmeasured',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwRegular,
              color: context.td.mut,
            ),
          ),
        ),
        if (note != null) TdHandNote(note, size: TdHandNoteSize.h3),
      ],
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
          todayValue: controller.isToday ? controller.hrvRangeTodayText : null,
          value: controller.hrvRangeAverageText,
          unit: 'ms',
        ),
        if (note == null)
          const SizedBox(height: _noteSpace)
        else
          TdHandNote(note, size: TdHandNoteSize.h3),
        TrendChartCard(
          chart: _rangeLine(
            metric: TrendsCopy.metricLabel(TrendsMetric.hrv),
            points: trend?.points ?? const [],
            fromDayKey: trend?.fromDayKey,
            toDayKey: trend?.toDayKey,
            height: controller.period.value == TrendPeriod.month ? 126 : 130,
            bandLow: controller.hrvBandLow,
            bandHigh: controller.hrvBandHigh,
          ),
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
    final bandLabel = isSdnn && bandLow != null && bandHigh != null
        ? TrendsCopy.usualBand(
            week ? controller.sdnnUsualLow7Text : controller.sdnnUsualLow30Text,
            week
                ? controller.sdnnUsualHigh7Text
                : controller.sdnnUsualHigh30Text,
            'ms',
          )
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _measurePills(context),
        TrendHero(
          caption: _averageCaption(controller.period.value),
          todayValue: !controller.isToday
              ? null
              : isSdnn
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
          chart: _rangeLine(
            metric: isSdnn ? 'SDNN' : 'RMSSD',
            points: points,
            fromDayKey: data?.fromDayKey,
            toDayKey: data?.toDayKey,
            height: week ? 130 : 126,
            bandLow: bandLow,
            bandHigh: bandHigh,
          ),
          gap: TdSize.sp10,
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
            selected: measure == HrvMeasure.rmssd,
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
            selected: measure == HrvMeasure.sdnn,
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
        TdCard(
          padding: const EdgeInsets.symmetric(
            vertical: TdSize.sp16,
            horizontal: TdSize.sp20,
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
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: 170,
              minWidth: double.infinity,
            ),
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

  String _averageCaption(TrendPeriod period) => switch (period) {
    TrendPeriod.day => '',
    TrendPeriod.week => 'AVERAGE · 7 DAYS',
    TrendPeriod.month => 'AVERAGE · 30 DAYS',
    TrendPeriod.sixMonths => 'AVERAGE · 6 MONTHS',
    TrendPeriod.year => 'AVERAGE · 6 MONTHS',
  };

  String _rangeLabel(String fromDayKey, String toDayKey) =>
      '${TrendsCopy.axisDate(fromDayKey)} – '
      '${TrendsCopy.axisDate(toDayKey)}';
}
