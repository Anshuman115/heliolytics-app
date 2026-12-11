// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trend_metric_parts.dart';

import 'trends_copy.dart';

/// How a shared day frame fills its minute card.
enum TrendsSharedDayKind {
  withMinutes,
  daySummaryOnly,
  seriesError,
  dayNoReading,
  noDayData,
}

/// The shared body sections of the Trends page. The Pen draws one row of
/// frames used by every metric: the day states, the range states and the
/// page states.
class TrendsSharedStateBody extends StatelessWidget {
  const TrendsSharedStateBody({super.key, required this.controller});

  final TrendsController controller;

  /// Whether [state] is drawn by the shared sections rather than a metric
  /// view.
  static bool handles(TrendsScreenState state) => switch (state) {
    TrendsScreenState.loading ||
    TrendsScreenState.failed ||
    TrendsScreenState.notConfigured ||
    TrendsScreenState.noDayData ||
    TrendsScreenState.dayNoReading ||
    TrendsScreenState.daySummaryOnly ||
    TrendsScreenState.seriesError ||
    TrendsScreenState.trendLoading ||
    TrendsScreenState.trendError ||
    TrendsScreenState.trendEmpty ||
    TrendsScreenState.hrvInfoSheet => true,
    _ => false,
  };

  @override
  Widget build(BuildContext context) {
    return switch (controller.screenState) {
      TrendsScreenState.loading ||
      TrendsScreenState.trendLoading => const _SkeletonBody(),
      TrendsScreenState.failed ||
      TrendsScreenState.notConfigured => _pageError(context),
      TrendsScreenState.trendError => _trendError(context),
      TrendsScreenState.trendEmpty => _trendEmpty(context),
      TrendsScreenState.noDayData => _day(TrendsSharedDayKind.noDayData),
      TrendsScreenState.dayNoReading => _day(TrendsSharedDayKind.dayNoReading),
      TrendsScreenState.daySummaryOnly => _day(
        TrendsSharedDayKind.daySummaryOnly,
      ),
      TrendsScreenState.seriesError => _day(TrendsSharedDayKind.seriesError),
      TrendsScreenState.hrvInfoSheet => _day(TrendsSharedDayKind.withMinutes),
      _ => const SizedBox.shrink(),
    };
  }

  Widget _day(TrendsSharedDayKind kind) =>
      _SharedDay(controller: controller, kind: kind);

  Widget _pageError(BuildContext context) => _stateColumn([
    TdBanner(
      icon: TdIcons.triangleAlert,
      title: TrendsCopy.pageErrorTitle,
      subtitle: TrendsCopy.pageErrorSubtitle,
      actionLabel: TrendsCopy.retry,
      size: TdBannerSize.problem,
      tone: TdBannerTone.accent,
      radius: TdSize.rCard,
      onAction: controller.retry,
    ),
    const _DashedCard(
      height: 220,
      title: TrendsCopy.pageErrorCardTitle,
      subtitle: TrendsCopy.pageErrorCardSubtitle,
    ),
    const TdHandNote(TrendsCopy.pageErrorNote),
  ]);

  Widget _trendError(BuildContext context) => _stateColumn([
    TdBanner(
      icon: TdIcons.triangleAlert,
      title: TrendsCopy.trendErrorTitle,
      subtitle: TrendsCopy.trendErrorSubtitle,
      actionLabel: TrendsCopy.retry,
      size: TdBannerSize.problem,
      tone: TdBannerTone.accent,
      radius: TdSize.rCard,
      onAction: controller.retry,
    ),
    const _DashedCard(
      height: 180,
      title: TrendsCopy.trendErrorCardTitle,
      subtitle: TrendsCopy.trendErrorCardSubtitle,
    ),
    const TdHandNote(TrendsCopy.trendErrorNote),
  ]);

  Widget _trendEmpty(BuildContext context) => _stateColumn([
    _TrendCard(controller: controller),
    const _DashedCard(
      height: 170,
      title: TrendsCopy.trendEmptyTitle,
      subtitle: TrendsCopy.trendEmptySubtitle,
    ),
    const TdHandNote(TrendsCopy.trendEmptyNote),
  ]);

  Widget _stateColumn(List<Widget> children) => Column(
    mainAxisAlignment: MainAxisAlignment.start,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: TdSize.sp10,
    children: children,
  );
}

/// The 40 px period skeleton the loading page draws in place of the period
/// control.
class TrendsPeriodSkeleton extends StatelessWidget {
  const TrendsPeriodSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: TdSize.sp40,
      decoration: BoxDecoration(
        color: context.td.well,
        borderRadius: BorderRadius.circular(TdSize.r8),
      ),
    );
  }
}

/// The 5-block metric switcher skeleton the loading page draws.
class TrendsMetricSwitcherSkeleton extends StatelessWidget {
  const TrendsMetricSwitcherSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 30,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _Block(width: 28, height: 28),
          _Block(width: 80),
          _Block(width: 96),
          _Block(width: 70),
          _Block(width: 28, height: 28),
        ],
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.width, this.height = 30});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.td.well,
        borderRadius: BorderRadius.circular(TdSize.r8),
      ),
    );
  }
}

class _SkeletonBody extends StatelessWidget {
  const _SkeletonBody();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    Widget block(double width, double height, double radius) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: td.well,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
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
            spacing: TdSize.sp10,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: block(120, 11, TdSize.rPill),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  block(150, 56, TdSize.r8),
                  Align(
                    alignment: Alignment.center,
                    child: block(90, 36, TdSize.r8),
                  ),
                ],
              ),
              block(double.infinity, 10, TdSize.rPill),
              block(double.infinity, 112, TdSize.r8),
            ],
          ),
        ),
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
            spacing: TdSize.sp12,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: block(130, 11, TdSize.rPill),
              ),
              Column(
                spacing: TdSize.sp8,
                children: [
                  for (var row = 0; row < 3; row++)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (var dot = 0; dot < 10; dot++)
                          const TdDot(kind: DotKind.empty),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SharedDay extends StatelessWidget {
  const _SharedDay({required this.controller, required this.kind});

  final TrendsController controller;
  final TrendsSharedDayKind kind;

  @override
  Widget build(BuildContext context) {
    final summary = _daySummary(controller);
    return Column(
      mainAxisAlignment: MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _DayCard(controller: controller, kind: kind),
        if (kind != TrendsSharedDayKind.dayNoReading &&
            kind != TrendsSharedDayKind.noDayData)
          _MinuteCard(controller: controller, kind: kind, summary: summary),
        if (kind == TrendsSharedDayKind.dayNoReading) ...[
          _DashedCard(
            height: 160,
            title: TrendsCopy.noReadingTitle,
            subtitle: TrendsCopy.noReadingSubtitle(
              TrendsCopy.metricLabel(controller.metric.value),
            ),
          ),
          const TdHandNote(TrendsCopy.noReadingNote),
        ] else if (kind == TrendsSharedDayKind.noDayData) ...[
          const _DashedCard(
            height: 170,
            title: TrendsCopy.noDayTitle,
            subtitle: TrendsCopy.noDaySubtitle,
          ),
          const TdHandNote(TrendsCopy.noDayNote),
        ] else if (kind == TrendsSharedDayKind.seriesError)
          const TdHandNote(TrendsCopy.seriesFailedNote)
        else if (kind == TrendsSharedDayKind.daySummaryOnly)
          const TdHandNote(TrendsCopy.summaryOnlyNote),
      ],
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({required this.controller, required this.kind});

  final TrendsController controller;
  final TrendsSharedDayKind kind;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final label = TrendsCopy.metricLabel(controller.metric.value);
    final missing =
        kind == TrendsSharedDayKind.dayNoReading ||
        kind == TrendsSharedDayKind.noDayData;
    final (pill, muted) = _pillFor(kind);
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp16,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp8,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp2,
              children: [
                TrendCaption(TrendsCopy.dayCaption(label)),
                SizedBox(
                  height: TdSize.fsDisplaySm,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.bottomLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          missing ? '—' : _dayValue(controller, label),
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsDisplaySm,
                            fontWeight: TdWeight.fwBold,
                            height: 1,
                            letterSpacing: -2.5,
                            color: missing ? td.dim : td.ink,
                          ),
                        ),
                        if (!missing &&
                            TrendsCopy.metricUnit(
                              controller.metric.value,
                            ).isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(left: TdSize.sp6),
                            child: Text(
                              TrendsCopy.metricUnit(controller.metric.value),
                              style: TextStyle(
                                fontFamily: TdFont.fontSans,
                                fontSize: TdSize.fsValue,
                                fontWeight: TdWeight.fwSemibold,
                                height: 24 / TdSize.fsValue,
                                color: td.mut,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp2,
            children: [
              Text(
                _dayLabel(controller.dayKey.value),
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsXs,
                  fontWeight: TdWeight.fwRegular,
                  letterSpacing: 1.2,
                  color: td.mut,
                ),
              ),
              if (pill != null)
                TdPill(
                  label: pill,
                  tone: muted
                      ? PillTone.well
                      : (pill == 'good' ? PillTone.accent : PillTone.well),
                  labelColor: muted ? td.mut : null,
                ),
            ],
          ),
        ],
      ),
    );
  }

  (String?, bool) _pillFor(TrendsSharedDayKind kind) => switch (kind) {
    TrendsSharedDayKind.dayNoReading => (TrendsCopy.noReadingPill, true),
    TrendsSharedDayKind.noDayData => (TrendsCopy.noMetricsPill, true),
    _ => (
      switch (controller.metricPill) {
        MetricPill.good => TrendsCopy.pillGood,
        MetricPill.normal => TrendsCopy.pillNormal,
        MetricPill.low => TrendsCopy.pillLow,
        MetricPill.high => TrendsCopy.pillHigh,
        null => null,
      },
      false,
    ),
  };
}

class _MinuteCard extends StatelessWidget {
  const _MinuteCard({
    required this.controller,
    required this.kind,
    required this.summary,
  });

  final TrendsController controller;
  final TrendsSharedDayKind kind;
  final MetricDaySummary? summary;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final metric = controller.metric.value;
    final filled = kind == TrendsSharedDayKind.withMinutes;
    final failed = kind == TrendsSharedDayKind.seriesError;
    final points = summary?.points ?? 0;
    final tiles = [
      (TrendsCopy.avg, _statText(metric, summary?.average)),
      (TrendsCopy.min, filled ? _statText(metric, summary?.min) : '—'),
      (TrendsCopy.max, filled ? _statText(metric, summary?.max) : '—'),
    ];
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
        spacing: failed ? TdSize.sp10 : TdSize.sp8,
        children: [
          const TrendCaption(TrendsCopy.minuteSeries),
          if (!failed) TrendStats(tiles: tiles, large: true),
          if (filled) ...[
            SizedBox(
              height: 112,
              child: TrendLineChart(
                points: summary?.chart ?? const [],
                bandLow: controller.hrvBandLow,
                bandHigh: controller.hrvBandHigh,
              ),
            ),
            _AxisRow(left: '00:00', middle: '$points pts', right: '23:59'),
          ] else if (failed) ...[
            Row(
              spacing: TdSize.sp10,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: td.ac,
                    borderRadius: BorderRadius.circular(TdSize.rLg),
                  ),
                  child: Icon(TdIcons.triangleAlert, size: 18, color: td.onac),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        TrendsCopy.seriesFailedTitle,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsBody,
                          fontWeight: TdWeight.fwBold,
                          height: 18 / TdSize.fsBody,
                          color: td.ink,
                        ),
                      ),
                      Text(
                        TrendsCopy.seriesFailedSubtitle,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsSm,
                          fontWeight: TdWeight.fwRegular,
                          height: 15 / TdSize.fsSm,
                          color: td.mut,
                        ),
                      ),
                    ],
                  ),
                ),
                TdPill(
                  label: TrendsCopy.retry,
                  tone: PillTone.ink,
                  onTap: controller.retry,
                ),
              ],
            ),
            const _DashedCard(
              height: 96,
              title: TrendsCopy.noMinuteTitle,
              subtitle: TrendsCopy.noMinuteSubtitle,
            ),
          ] else ...[
            const _DashedCard(
              height: 96,
              title: TrendsCopy.summaryOnlyTitle,
              subtitle: TrendsCopy.summaryOnlySubtitle,
            ),
            const _AxisRow(left: '0 pts', right: TrendsCopy.nightlySummary),
          ],
        ],
      ),
    );
  }
}

class _AxisRow extends StatelessWidget {
  const _AxisRow({required this.left, this.middle, required this.right});

  final String left;
  final String? middle;
  final String right;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsCaption,
      fontWeight: TdWeight.fwRegular,
      color: context.td.mut,
    );
    return Row(
      children: [
        Text(left, style: style),
        if (middle != null) ...[const Spacer(), Text(middle!, style: style)],
        const Spacer(),
        Text(right, style: style),
      ],
    );
  }
}

class _TrendCard extends StatelessWidget {
  const _TrendCard({required this.controller});

  final TrendsController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final label = TrendsCopy.metricLabel(controller.metric.value);
    final period = controller.period.value;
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
        spacing: TdSize.sp6,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp8,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: TdSize.sp2,
                  children: [
                    TrendCaption(
                      TrendsCopy.trendCaption(label, period),
                      maxLines: 2,
                    ),
                    SizedBox(
                      height: TdSize.fsDisplaySm,
                      child: Text(
                        '—',
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsDisplaySm,
                          fontWeight: TdWeight.fwBold,
                          height: 1,
                          letterSpacing: -2.5,
                          color: td.dim,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              TdPill(
                label: TrendsCopy.noTrendPill,
                tone: PillTone.well,
                labelColor: td.mut,
              ),
            ],
          ),
          TrendPeriodNav(label: _rangeLabel(controller)),
        ],
      ),
    );
  }
}

class _DashedCard extends StatelessWidget {
  const _DashedCard({
    required this.height,
    required this.title,
    required this.subtitle,
  });

  final double height;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: TdSize.sp16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(TdSize.r22),
        border: Border.all(color: td.dl),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: TdSize.sp8,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: TdSize.sp6,
            children: [
              for (var dash = 0; dash < 9; dash++)
                Container(width: 18, height: 3, color: td.df),
            ],
          ),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBodyLg,
              fontWeight: TdWeight.fwBold,
              color: td.ink,
            ),
          ),
          Text(
            subtitle,
            textAlign: TextAlign.center,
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
}

/// The metric info sheet of the shared Trends frames: the scrim and the card
/// above the bottom nav.
class TrendsMetricInfoSheet extends StatelessWidget {
  const TrendsMetricInfoSheet({super.key, required this.controller});

  final TrendsController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final label = TrendsCopy.metricLabel(controller.metric.value);
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: controller.hideInfoSheet,
          child: ColoredBox(color: td.ink.withValues(alpha: 0.45)),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            height: 308,
            padding: const EdgeInsets.fromLTRB(
              TdSize.sp20,
              TdSize.sp12,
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
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: td.line,
                      borderRadius: BorderRadius.circular(TdSize.rBar),
                    ),
                  ),
                ),
                const TrendCaption(TrendsCopy.metricInfoCaption),
                Row(
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsNum30,
                        fontWeight: TdWeight.fwBold,
                        height: 38 / TdSize.fsNum30,
                        color: td.ink,
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: controller.hideInfoSheet,
                      child: Container(
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: td.well,
                          borderRadius: BorderRadius.circular(TdSize.rXl),
                        ),
                        child: Icon(TdIcons.x, size: 16, color: td.ink),
                      ),
                    ),
                  ],
                ),
                Text(
                  TrendsCopy.metricInfoBody,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBodyLg,
                    fontWeight: TdWeight.fwRegular,
                    height: 21 / TdSize.fsBodyLg,
                    color: td.mut,
                  ),
                ),
                Row(
                  spacing: TdSize.sp8,
                  children: [
                    TdPill(label: controller.hrvRangeText, tone: PillTone.well),
                    const TdPill(
                      label: TrendsCopy.personalBaseline,
                      tone: PillTone.well,
                    ),
                  ],
                ),
                TdButton(
                  label: TrendsCopy.gotIt,
                  icon: TdIcons.check,
                  onPressed: controller.hideInfoSheet,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

MetricDaySummary? _daySummary(TrendsController controller) =>
    switch (controller.metric.value) {
      TrendsMetric.hrv => controller.hrvDay.value,
      TrendsMetric.rhr => controller.rhrDay.value,
      TrendsMetric.heartRate => controller.heartRateDay.value,
      TrendsMetric.spo2 => controller.spo2Day.value,
      TrendsMetric.breath => controller.breathDay.value,
      TrendsMetric.temp => controller.tempDay.value?.minute,
      TrendsMetric.avgHr => controller.avgHrDay.value?.metric,
      TrendsMetric.efficiency => controller.efficiencyDay.value?.metric,
      TrendsMetric.sleepHrs => controller.sleepHrsDay.value?.metric,
      TrendsMetric.inBed => controller.inBedDay.value?.metric,
      _ => null,
    };

String _dayValue(TrendsController controller, String label) =>
    switch (controller.metric.value) {
      TrendsMetric.recovery => controller.recoveryValueText,
      TrendsMetric.sleep => controller.sleepScoreText,
      TrendsMetric.stress => controller.stressValueText,
      TrendsMetric.hrv => controller.hrvTodayText,
      TrendsMetric.rhr => controller.rhrValueText,
      TrendsMetric.heartRate => controller.hrValueText,
      TrendsMetric.spo2 => controller.spo2ValueText,
      TrendsMetric.breath => controller.breathDayValueText,
      TrendsMetric.temp => controller.tempValueText,
      TrendsMetric.load => controller.loadValueText,
      TrendsMetric.calories => controller.caloriesValueText,
      TrendsMetric.avgHr => controller.avgHrValueText,
      TrendsMetric.efficiency => controller.efficiencyValueText,
      TrendsMetric.sleepHrs => controller.sleepHrsValueText,
      TrendsMetric.inBed => controller.inBedValueText,
    };

String _statText(TrendsMetric metric, double? value) {
  if (value == null) return '—';
  final decimals = switch (metric) {
    TrendsMetric.spo2 || TrendsMetric.breath || TrendsMetric.temp => 1,
    _ => 0,
  };
  return value.toStringAsFixed(decimals);
}

String _dayLabel(String dayKey) {
  final date = DateFormat('EEE d MMM').format(dayKeyToDate(dayKey));
  return '‹ ${date.toUpperCase()} ›';
}

String _rangeLabel(TrendsController controller) {
  final format = DateFormat('d MMM');
  final from = format.format(
    dayKeyToDate(controller.period.value.fromDayKey(controller.dayKey.value)),
  );
  final to = format.format(dayKeyToDate(controller.dayKey.value));
  return '$from – $to';
}
