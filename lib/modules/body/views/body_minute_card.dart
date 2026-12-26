// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/day_clocks.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/widgets/chart_bounds.dart';
import 'package:heliolytics/core/widgets/chart_clocks.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/hr_detail.dart';
import 'package:heliolytics/modules/body/controllers/body_controller.dart';
import 'package:heliolytics/modules/body/views/body_copy.dart';
import 'package:heliolytics/modules/body/views/body_hr_chart.dart';

/// The minute heart-rate card: the day chart, the ten-minute detail, and the
/// two empty variants.
class BodyMinuteCard extends StatelessWidget {
  const BodyMinuteCard({super.key, required this.controller, required this.state});

  final BodyController controller;
  final BodyPageState state;

  /// The day chart's height per OpenPencil state.
  static double dayChartHeight(BodyPageState state) => switch (state) {
    BodyPageState.spo2Missing => 96,
    BodyPageState.latest ||
    BodyPageState.spotReadings ||
    BodyPageState.noSpotReadings => 128,
    _ => 84,
  };

  @override
  Widget build(BuildContext context) {
    return switch (state) {
      BodyPageState.resting => const _MinuteEmpty(
        lead: null,
        body: BodyCopy.nothingMeasured,
        tail: BodyCopy.noMinuteBeats,
      ),
      BodyPageState.noData => const _MinuteEmpty(
        lead: BodyCopy.noHeartRate,
        body: BodyCopy.strapRecordedNothing,
        tail: null,
      ),
      BodyPageState.hrDetail => _Detail(controller: controller),
      BodyPageState.noSecondBySecondData => _NoSecondBySecond(
        controller: controller,
      ),
      _ => _Day(controller: controller, state: state),
    };
  }
}

class _Day extends StatelessWidget {
  const _Day({required this.controller, required this.state});

  final BodyController controller;
  final BodyPageState state;

  static const double _minute = 1 / Duration.minutesPerDay;

  /// Minute readings join; a missed minute leaves the line open.
  static const double _maxStep = 1.5 * _minute;

  @override
  Widget build(BuildContext context) {
    final samples = controller.minuteSamples;
    final values = [for (final sample in samples) sample.bpm];
    // The axis below spans the whole day, so a sample sits at its time.
    final positions = [
      for (final sample in samples) dayFraction(sample.sampledAt),
    ];
    final clocks = dayClocks(controller.dayKey);
    String readingAt(int index) => BodyCopy.readingAt(
      values[index],
      formatChartTime(samples[index].sampledAt),
    );
    return _Card(
      children: [
        const _Caption(BodyCopy.minuteHeartRate),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: TdSize.sp8,
          children: [
            _Stat(label: BodyCopy.avg, value: controller.minuteAvg),
            _Stat(label: BodyCopy.min, value: controller.minuteMin),
            _Stat(label: BodyCopy.max, value: controller.minuteMax),
            _Stat(label: BodyCopy.points, value: controller.minutePointCount),
          ],
        ),
        BodyHrChart(
          values: values,
          positions: positions,
          maxStep: _maxStep,
          height: BodyMinuteCard.dayChartHeight(state),
          summary: BodyCopy.chartSummary(
            from: formatChartTime(clocks.first),
            to: formatChartTime(clocks.last),
            low: controller.minuteMin ?? _extreme(values, highest: false),
            high: controller.minuteMax ?? _extreme(values, highest: true),
            gaps: _gaps(positions, _maxStep),
          ),
          onTapIndex: samples.isEmpty
              ? null
              : (index) => controller.openDetailAt(samples[index].sampledAt),
          readingAt: readingAt,
          // One step covers the ten minutes a tap opens.
          stepBy: BodyController.windowLength.inMinutes * _minute,
        ),
        ExcludeSemantics(child: ChartClocks(times: clocks)),
      ],
    );
  }
}

int? _extreme(List<int> values, {required bool highest}) {
  if (values.isEmpty) return null;
  return values.reduce((a, b) => (b > a) == highest ? b : a);
}

/// The breaks between measured runs.
int _gaps(List<double> positions, double maxStep) {
  if (positions.isEmpty) return 0;
  return chartRuns(
        positions.length,
        x: (index) => positions[index],
        maxStep: maxStep,
      ).length -
      1;
}

class _Detail extends StatelessWidget {
  const _Detail({required this.controller});

  final BodyController controller;

  /// The longest silence the timed line still joins.
  static const Duration _maxGap = Duration(seconds: 90);

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final window = controller.detailWindow;
    if (window == null) return _NoSecondBySecond(controller: controller);
    final values = [for (final point in window.points) point.bpm];
    final maxBpm = window.maxBpm ?? _extreme(values, highest: true);
    final minBpm = window.minBpm ?? _extreme(values, highest: false);
    final span = window.to.difference(window.from).inMicroseconds;
    final positions = span <= 0
        ? null
        : [
            for (final point in window.points)
              (point.sampledAt.difference(window.from).inMicroseconds / span).clamp(
                0.0,
                1.0,
              ),
          ];
    final maxStep = span <= 0
        ? double.infinity
        : _maxGap.inMicroseconds / span;
    return _Card(
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: TdSize.sp8,
          runSpacing: TdSize.sp4,
          children: [
            const _Caption(BodyCopy.everySecond),
            _BackToDayPill(onTap: controller.closeDetail),
          ],
        ),
        Text(
          '${formatChartTime(window.from)}-${formatChartTime(window.to)}',
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsCaption,
            fontWeight: TdWeight.fwRegular,
            color: colors.mut,
            height: 14 / TdSize.fsCaption,
          ),
        ),
        BodyHrChart(
          values: values,
          positions: positions,
          maxStep: maxStep,
          height: 128,
          summary: BodyCopy.chartSummary(
            from: formatChartTime(window.from),
            to: formatChartTime(window.to),
            low: minBpm,
            high: maxBpm,
            gaps: positions == null ? 0 : _gaps(positions, maxStep),
          ),
          maxLabel: maxBpm == null ? null : '$maxBpm ${BodyCopy.bpm}',
          minLabel: minBpm?.toString(),
        ),
        ExcludeSemantics(child: ChartClocks(times: _axis(window))),
      ],
    );
  }

  /// Six labels across the window, first to last.
  static List<DateTime> _axis(HrSecondBySecond window) {
    final span = window.to.difference(window.from);
    return [
      for (var i = 0; i < 6; i++)
        window.from.add(span * (i / 5)),
    ];
  }
}

class _NoSecondBySecond extends StatelessWidget {
  const _NoSecondBySecond({required this.controller});

  final BodyController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final loading = controller.detailLoading.value;
    final failed = controller.detailFailed.value;
    final window = loading || failed ? null : controller.detailWindow;
    return _Card(
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: TdSize.sp8,
          runSpacing: TdSize.sp4,
          children: [
            const _Caption(BodyCopy.everySecond),
            _BackToDayPill(onTap: controller.closeDetail),
          ],
        ),
        if (window != null)
          Text(
            '${formatChartTime(window.from)}-${formatChartTime(window.to)}',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
            ),
          ),
        Container(
          height: 128,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.well,
            borderRadius: BorderRadius.circular(TdSize.rLg),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: TdSize.sp8,
            children: [
              Text(
                loading
                    ? BodyCopy.loading
                    : failed
                    ? BodyCopy.couldNotLoad
                    : BodyCopy.notSyncedYet,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsSm,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 15 / TdSize.fsSm,
                ),
              ),
              if (failed)
                TdPill(
                  label: BodyCopy.retry,
                  tone: PillTone.ink,
                  size: PillSize.compact,
                  onTap: controller.retryDetail,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BackToDayPill extends StatelessWidget {
  const _BackToDayPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: TdSize.sp12,
          vertical: TdSize.sp6,
        ),
        decoration: BoxDecoration(
          color: colors.well,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Text(
          BodyCopy.backToDay,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsSm,
            fontWeight: TdWeight.fwBold,
            color: colors.ink,
          ),
        ),
      ),
    );
  }
}

class _MinuteEmpty extends StatelessWidget {
  const _MinuteEmpty({this.lead, required this.body, this.tail});

  /// The bold line under the caption, when OpenPencil puts it first.
  final String? lead;
  final String body;
  final String? tail;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          const _Caption(BodyCopy.minuteHeartRate),
          if (lead != null) _Bold(lead!),
          _Dashed(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: TdSize.sp8,
              children: [
                Icon(TdIcons.activity, size: 16, color: colors.dim),
                Flexible(
                  child: Text(
                    body,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsSm,
                      fontWeight: TdWeight.fwRegular,
                      color: colors.mut,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (tail != null) _Bold(tail!),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return TdCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp20,
        vertical: TdSize.sp14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: children,
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsCaption,
      fontWeight: TdWeight.fwMedium,
      color: context.td.mut,
      height: 14 / TdSize.fsCaption,
    ),
  );
}

class _Bold extends StatelessWidget {
  const _Bold(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsLabel,
      fontWeight: TdWeight.fwBold,
      color: context.td.ink,
      height: 17 / TdSize.fsLabel,
    ),
  );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final int? value;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsXs,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              height: 13 / TdSize.fsXs,
            ),
          ),
          Text(
            value?.toString() ?? '\u2014',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsTitle,
              fontWeight: TdWeight.fwBold,
              color: colors.ink,
              height: 17 / TdSize.fsTitle,
            ),
          ),
        ],
      ),
    );
  }
}

class _Dashed extends StatelessWidget {
  const _Dashed({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      constraints: const BoxConstraints(minHeight: 62),
      padding: const EdgeInsets.all(TdSize.sp8),
      decoration: BoxDecoration(
        border: Border.all(
          color: colors.df,
          width: TdSize.rHair,
          strokeAlign: BorderSide.strokeAlignInside,
        ),
        borderRadius: BorderRadius.circular(TdSize.rLg),
      ),
      child: Center(heightFactor: 1, child: child),
    );
  }
}
