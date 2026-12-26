// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/widgets/chart_bounds.dart';
import 'package:heliolytics/core/widgets/chart_clocks.dart';
import 'package:heliolytics/core/widgets/components/td_back_bar.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/core/widgets/components/td_legend.dart';
import 'package:heliolytics/core/widgets/components/td_pill.dart';
import 'package:heliolytics/core/widgets/components/td_skeleton.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/td_screen.dart';
import 'package:heliolytics/data/models/night_vitals.dart';
import 'package:heliolytics/modules/health_metrics/controllers/night_vitals_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_parts.dart';
import 'package:heliolytics/modules/health_metrics/views/night_vitals_copy.dart';

/// Health metrics › Night vitals: the lowest and average asleep heart rate,
/// the heart rate and breathing lines over the night, and the night's HRV.
class NightVitalsView extends GetView<NightVitalsController> {
  const NightVitalsView({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = controller.pageState;
      return TdScreen(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: TdSize.sp10,
          children: [
            const TdBackBar(
              title: NightVitalsCopy.title,
              padding: EdgeInsets.zero,
            ),
            ...switch (state) {
              NightVitalsPageState.loading => const [
                TdLoading(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: TdSize.sp10,
                    children: [
                      _HeroSkeleton(),
                      _ChartSkeleton(),
                      _TilesSkeleton(),
                    ],
                  ),
                ),
              ],
              NightVitalsPageState.failed => [
                HealthMetricsBanner(
                  failed: false,
                  prominent: true,
                  title: NightVitalsCopy.couldNotLoad,
                  subtitle: NightVitalsCopy.title,
                  icon: TdIcons.triangleAlert,
                  actionLabel: NightVitalsCopy.retry,
                  onRetry: controller.retry,
                ),
                const _FailedHero(),
                const _StatusCard(),
                _NoteRow(
                  controller.phoneOffline
                      ? NightVitalsCopy.checkConnection
                      : HealthMetricsCopy.cloudIsQuiet,
                ),
              ],
              NightVitalsPageState.offline => [
                HealthMetricsBanner(
                  failed: false,
                  prominent: true,
                  title: HealthMetricsCopy.offlineTitle,
                  subtitle: NightVitalsCopy.savedCopyAt(
                    controller.savedCopyClock ?? HealthMetricsCopy.dash,
                  ),
                  icon: TdIcons.wifiOff,
                  actionLabel: NightVitalsCopy.retry,
                  onRetry: controller.retry,
                ),
                _HeroCard(
                  controller: controller,
                  note: NightVitalsCopy.savedCopy,
                ),
                _NightCard(controller: controller),
                _Signals(controller: controller),
              ],
              NightVitalsPageState.lines || NightVitalsPageState.noNightHr => [
                _HeroCard(controller: controller, note: controller.note),
                _NightCard(controller: controller),
                _Signals(controller: controller),
              ],
            },
          ],
        ),
      );
    });
  }
}

/// The night's lowest and average heart rate. A night with neither figure nor
/// line draws the smaller no reading card, with no guess at the cause.
class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.controller, this.note});

  final NightVitalsController controller;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final min = controller.hrMin;
    final avg = controller.hrAvgAsleep;
    final lowClock = controller.hrMinClock;
    if (min == null && avg == null && !controller.hasNightHr) {
      return _NoReadingHero(day: controller.dayKey.value);
    }
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          _CaptionRow(
            caption: NightVitalsCopy.lowestCaption,
            value: NightVitalsCopy.dayLabel(controller.dayKey.value),
          ),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: TdSize.sp8,
              runSpacing: TdSize.sp6,
              children: [
                MergeSemantics(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      spacing: TdSize.sp6,
                      children: [
                        Text(
                          min?.toString() ?? NightVitalsCopy.dash,
                          semanticsLabel: min == null
                              ? NightVitalsCopy.notRecorded
                              : null,
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsHero,
                            fontWeight: TdWeight.fwBold,
                            letterSpacing: -5,
                            height: 0.95,
                            color: td.ink,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: TdSize.sp6),
                          child: Text(
                            NightVitalsCopy.unitBpm,
                            style: TextStyle(
                              fontFamily: TdFont.fontSans,
                              fontSize: TdSize.fsTitleSm,
                              fontWeight: TdWeight.fwSemibold,
                              color: td.mut,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (avg != null)
                  TdPill(
                    label: NightVitalsCopy.avgAsleep(avg),
                    icon: TdIcons.heart,
                    size: PillSize.action,
                  ),
              ],
            ),
          ),
          Container(
            constraints: const BoxConstraints(minHeight: 30),
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: TdSize.sp8,
                children: [
                  if (lowClock != null)
                    Text(
                      NightVitalsCopy.lowestAt(lowClock),
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsLabel,
                        fontWeight: TdWeight.fwRegular,
                        color: td.mut,
                      ),
                    ),
                  if (note != null) TdHandNote(note!),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoReadingHero extends StatelessWidget {
  const _NoReadingHero({required this.day});

  final String day;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          _CaptionRow(
            caption: NightVitalsCopy.lowestCaption,
            value: NightVitalsCopy.dayLabel(day),
          ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: TdSize.sp8,
            runSpacing: TdSize.sp6,
            children: [
              // The pill says it.
              ExcludeSemantics(
                child: Text(
                  NightVitalsCopy.dash,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsNum44,
                    fontWeight: TdWeight.fwBold,
                    height: 1,
                    color: td.dim,
                  ),
                ),
              ),
              DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  border: Border.all(color: td.df, width: 1.5),
                  borderRadius: BorderRadius.circular(TdSize.rPill),
                ),
                child: TdPill(
                  label: NightVitalsCopy.noReading,
                  icon: TdIcons.heart,
                  size: PillSize.action,
                  fillColor: Colors.transparent,
                  labelColor: td.mut,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CaptionRow extends StatelessWidget {
  const _CaptionRow({required this.caption, required this.value});

  final String caption;
  final String value;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 15),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: TdSize.sp8,
        children: [
          Text(
            caption,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              letterSpacing: TdSize.lsCaps,
              color: td.mut,
            ),
          ),
          Text(
            value,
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

class _NightCard extends StatelessWidget {
  const _NightCard({required this.controller});

  final NightVitalsController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final start = controller.sleepStartClock;
    final end = controller.sleepEndClock;
    final axis = controller.axis;
    final heart = controller.hrSeries;
    final breath = controller.breathSeries;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          _CaptionRow(
            caption: NightVitalsCopy.overTheNight,
            value: start == null || end == null
                ? NightVitalsCopy.dash
                : NightVitalsCopy.window(start, end),
          ),
          _Legend(
            color: heart.isEmpty ? null : td.dg,
            label: NightVitalsCopy.heartRateLegend,
          ),
          if (heart.isEmpty || axis == null)
            _EmptyChart(
              height: 56,
              label: NightVitalsCopy.noHeartRate,
              color: td.well,
            )
          else
            _Chart(
              height: 96,
              name: NightVitalsCopy.heartRateName,
              unit: NightVitalsCopy.unitBpm,
              points: heart,
              axis: axis,
              color: td.dg,
              low: controller.hrLowPoint,
            ),
          _Legend(
            color: breath.isEmpty ? null : td.df,
            label: NightVitalsCopy.breathingLegend,
          ),
          if (breath.isEmpty || axis == null)
            _EmptyChart(
              height: 56,
              label: NightVitalsCopy.noBreathingLine,
              color: td.well,
            )
          else
            _Chart(
              height: 56,
              name: NightVitalsCopy.breathingName,
              unit: NightVitalsCopy.unitRpm,
              points: breath,
              axis: axis,
              color: td.df,
            ),
          if (axis != null)
            ExcludeSemantics(child: ChartClocks(times: controller.clockTimes)),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  /// The line's colour; null outlines an empty dot for a line not recorded.
  final Color? color;
  final String label;

  static const double _dot = 8;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 15),
    child: Align(
      alignment: Alignment.centerLeft,
      heightFactor: 1,
      child: TdLegend(
        dotColor: color,
        dotSize: _dot,
        marker: color == null
            ? Container(
                width: _dot,
                height: _dot,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: context.td.dl,
                  border: Border.all(color: context.td.df),
                ),
              )
            : null,
        gap: TdSize.sp6,
        label: label,
      ),
    ),
  );
}

/// One line of the night on the shared time axis.
class _Chart extends StatelessWidget {
  const _Chart({
    required this.height,
    required this.name,
    required this.unit,
    required this.points,
    required this.axis,
    required this.color,
    this.low,
  });

  final double height;
  final String name;
  final String unit;
  final List<NightVitalsPoint> points;
  final (DateTime, DateTime) axis;
  final Color color;

  /// The point the low ring sits on; null draws none.
  final NightVitalsPoint? low;

  /// A line may skip half a reading more than one; a longer hole stays blank.
  static final double _maxStep =
      NightVitalsController.pointSpacing.inSeconds / 60 * 1.5;

  @override
  Widget build(BuildContext context) {
    final (from, to) = axis;
    var lowest = points.first.value;
    var highest = lowest;
    for (final point in points) {
      if (point.value < lowest) lowest = point.value;
      if (point.value > highest) highest = point.value;
    }
    final runs = chartRuns(
      points.length,
      x: (index) => points[index].ts.difference(from).inSeconds / 60,
      maxStep: _maxStep,
    ).toList();
    return Semantics(
      container: true,
      label: NightVitalsCopy.chartSpoken(
        name: name,
        unit: unit,
        low: lowest,
        high: highest,
        gaps: runs.length - 1,
        from: from == to ? null : formatChartTime(from),
        to: from == to ? null : formatChartTime(to),
      ),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: context.td.well,
          borderRadius: BorderRadius.circular(TdSize.rLg),
        ),
        child: CustomPaint(
          painter: _ChartPainter(
            points: points,
            runs: runs,
            from: from,
            to: to,
            color: color,
            accent: context.td.ac,
            low: low,
          ),
        ),
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.points,
    required this.runs,
    required this.from,
    required this.to,
    required this.color,
    required this.accent,
    this.low,
  });

  final List<NightVitalsPoint> points;
  final List<(int, int)> runs;
  final DateTime from;
  final DateTime to;
  final Color color;
  final Color accent;
  final NightVitalsPoint? low;

  static const double _ring = 12;
  static const double _dot = 2.5;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final (bottom, top) = chartLineBounds(points.map((point) => point.value));
    final span = to.difference(from).inSeconds;
    // The ring keeps its whole circle on the well, above and below.
    final inset = low == null ? TdSize.sp4 : _ring + 1;
    final plot = size.height - inset * 2;
    Offset at(NightVitalsPoint point) => Offset(
      span == 0
          ? size.width / 2
          : (point.ts.difference(from).inSeconds / span).clamp(0.0, 1.0) *
                size.width,
      inset + (top - point.value) / (top - bottom) * plot,
    );

    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final dot = Paint()..color = color;
    for (final (first, last) in runs) {
      if (first == last) {
        canvas.drawCircle(at(points[first]), _dot, dot);
        continue;
      }
      final start = at(points[first]);
      final path = Path()..moveTo(start.dx, start.dy);
      for (var index = first + 1; index <= last; index++) {
        final next = at(points[index]);
        path.lineTo(next.dx, next.dy);
      }
      canvas.drawPath(path, line);
    }

    final lowest = low;
    if (lowest == null) return;
    final center = at(lowest);
    canvas.drawCircle(
      center,
      _ring,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    canvas.drawCircle(center, 7, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.points != points ||
      old.from != from ||
      old.to != to ||
      old.color != color ||
      old.accent != accent ||
      old.low != low;
}

/// The night's three figures, each drawn from its own reading.
class _Signals extends StatelessWidget {
  const _Signals({required this.controller});

  final NightVitalsController controller;

  @override
  Widget build(BuildContext context) {
    final breath = controller.breathMean;
    final hrv = controller.hrv;
    final tiles = <(String, String?)>[
      (NightVitalsCopy.signalAvgHr, controller.hrAvgAsleep?.toString()),
      (
        NightVitalsCopy.signalBreath,
        breath == null ? null : NightVitalsCopy.figure(breath),
      ),
      (
        NightVitalsCopy.signalHrv,
        hrv == null ? null : NightVitalsCopy.figure(hrv),
      ),
    ];
    final page = MediaQuery.sizeOf(context).width - TdSize.sp16 * 2;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    // Three tiles no longer hold `14.2` and its name once the text is large.
    if ((page - TdSize.sp8 * 2) / 3 < 64 * scale) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          for (final (label, value) in tiles)
            _SignalTile(label: label, value: value),
        ],
      );
    }
    return Row(
      spacing: TdSize.sp8,
      children: [
        for (final (label, value) in tiles)
          Expanded(
            child: _SignalTile(label: label, value: value),
          ),
      ],
    );
  }
}

class _SignalTile extends StatelessWidget {
  const _SignalTile({required this.label, required this.value});

  final String label;

  /// Null outlines the tile and draws a dash.
  final String? value;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final faded = value == null;
    return MergeSemantics(
      child: Container(
        constraints: const BoxConstraints(minHeight: 57),
        padding: const EdgeInsets.fromLTRB(
          TdSize.sp10,
          TdSize.sp9,
          TdSize.sp10,
          TdSize.sp8,
        ),
        decoration: BoxDecoration(
          color: faded ? null : td.well,
          borderRadius: BorderRadius.circular(TdSize.rTile),
        ),
        foregroundDecoration: faded
            ? BoxDecoration(
                border: Border.all(color: td.df, width: 1.5),
                borderRadius: BorderRadius.circular(TdSize.rTile),
              )
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp2,
          children: [
            Text(
              label,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwRegular,
                color: td.mut,
              ),
            ),
            Text(
              value ?? NightVitalsCopy.dash,
              semanticsLabel: faded ? NightVitalsCopy.notRecorded : null,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsValue,
                fontWeight: TdWeight.fwBold,
                height: 24 / TdSize.fsValue,
                color: faded ? td.dim : td.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyChart extends StatelessWidget {
  const _EmptyChart({
    required this.height,
    required this.label,
    required this.color,
  });

  final double height;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(TdSize.rLg),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: TdSize.fsLabel,
          fontWeight: TdWeight.fwRegular,
          color: context.td.mut,
        ),
      ),
    );
  }
}

class _NoteRow extends StatelessWidget {
  const _NoteRow(this.note);

  final String note;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 30,
      child: Align(alignment: Alignment.centerRight, child: TdHandNote(note)),
    );
  }
}

class _FailedHero extends StatelessWidget {
  const _FailedHero();

  @override
  Widget build(BuildContext context) {
    return const TdCard(
      padding: EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp6,
        children: [
          _CaptionRow(
            caption: NightVitalsCopy.lowestCaption,
            value: NightVitalsCopy.dash,
          ),
          _PendingNumber(width: 128),
        ],
      ),
    );
  }
}

class _PendingNumber extends StatelessWidget {
  const _PendingNumber({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: 88,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp8,
          children: [
            for (var index = 0; index < 2; index++)
              Container(
                width: width,
                height: TdSize.sp16,
                decoration: BoxDecoration(
                  color: td.dl,
                  borderRadius: BorderRadius.circular(TdSize.rPill),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp12,
        children: [
          Row(
            spacing: TdSize.sp4,
            children: [
              for (var index = 0; index < 11; index++)
                Expanded(
                  child: Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: td.dl,
                      borderRadius: BorderRadius.circular(TdSize.rXs),
                    ),
                  ),
                ),
            ],
          ),
          Text(
            NightVitalsCopy.nothingToShow,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsBody,
              fontWeight: TdWeight.fwRegular,
              color: td.mut,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroSkeleton extends StatelessWidget {
  const _HeroSkeleton();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp10,
        children: [
          _bar(td.dl, 120, 16),
          _bar(td.dl, 128, 58, radius: TdSize.rXl),
          _bar(td.dl, 288, 10),
          _bar(td.dl, 200, 10),
        ],
      ),
    );
  }
}

class _ChartSkeleton extends StatelessWidget {
  const _ChartSkeleton();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp8,
        children: [
          _bar(td.dl, 110, 10),
          Container(
            height: 96,
            decoration: BoxDecoration(
              color: td.well,
              borderRadius: BorderRadius.circular(TdSize.rLg),
            ),
          ),
          _bar(td.dl, 110, 10),
          Container(
            height: 56,
            decoration: BoxDecoration(
              color: td.well,
              borderRadius: BorderRadius.circular(TdSize.rLg),
            ),
          ),
        ],
      ),
    );
  }
}

class _TilesSkeleton extends StatelessWidget {
  const _TilesSkeleton();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Row(
      spacing: TdSize.sp8,
      children: [
        for (var index = 0; index < 3; index++)
          Expanded(
            child: Container(
              height: 57,
              decoration: BoxDecoration(
                color: td.well,
                borderRadius: BorderRadius.circular(TdSize.rTile),
              ),
            ),
          ),
      ],
    );
  }
}

Widget _bar(
  Color color,
  double width,
  double height, {
  double radius = TdSize.rPill,
}) => Container(
  width: width,
  height: height,
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(radius),
  ),
);
