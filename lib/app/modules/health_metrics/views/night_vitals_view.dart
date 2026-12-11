// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/app/core/widgets/components/td_icon_button.dart';
import 'package:heliolytics/app/core/widgets/components/td_pill.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/core/widgets/td_screen.dart';
import 'package:heliolytics/app/data/models/night_vitals.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/night_vitals_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_parts.dart';
import 'package:heliolytics/app/modules/health_metrics/views/night_vitals_copy.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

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
            const _BackBar(),
            ...switch (state) {
              NightVitalsPageState.loading => const [
                _HeroSkeleton(),
                _ChartSkeleton(),
                _TilesSkeleton(),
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
                const _NoteRow(NightVitalsCopy.checkConnection),
              ],
              NightVitalsPageState.noNightHr => [
                HealthMetricsBanner(
                  failed: false,
                  prominent: true,
                  title: NightVitalsCopy.noNightHrTitle,
                  subtitle: NightVitalsCopy.noNightHrSubtitle,
                  icon: TdIcons.watch,
                  actionLabel: NightVitalsCopy.strap,
                  onRetry: () => Get.toNamed<void>(Routes.strap),
                ),
                _NoNightHero(controller: controller),
                _NoNightCard(controller: controller),
                _Signals(controller: controller, hasNightHr: false),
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
                Opacity(
                  opacity: HealthMetricsCopy.cachedFade,
                  child: _HeroCard(
                    controller: controller,
                    note: NightVitalsCopy.savedCopy,
                  ),
                ),
                Opacity(
                  opacity: HealthMetricsCopy.cachedFade,
                  child: _NightCard(controller: controller),
                ),
                Opacity(
                  opacity: HealthMetricsCopy.cachedFade,
                  child: _Signals(controller: controller, hasNightHr: true),
                ),
              ],
              NightVitalsPageState.lines => [
                _HeroCard(controller: controller, note: controller.note),
                _NightCard(controller: controller),
                _Signals(controller: controller, hasNightHr: true),
              ],
            },
          ],
        ),
      );
    });
  }
}

class _BackBar extends StatelessWidget {
  const _BackBar();

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return SizedBox(
      height: 42,
      child: Row(
        spacing: TdSize.sp10,
        children: [
          TdIconButton(
            icon: TdIcons.chevronLeft,
            onPressed: () => Get.back<void>(),
          ),
          Expanded(
            child: Text(
              NightVitalsCopy.title,
              maxLines: 1,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitle,
                fontWeight: TdWeight.fwBold,
                color: td.ink,
              ),
            ),
          ),
          const TdIconButton(icon: TdIcons.calendar),
          const TdIconButton(icon: TdIcons.info),
        ],
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.controller, this.note});

  final NightVitalsController controller;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final min = controller.hrMin;
    final avg = controller.hrAvgAsleep;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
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
            height: 91,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: TdSize.sp6,
                  children: [
                    Text(
                      min?.toString() ?? NightVitalsCopy.dash,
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
                if (avg != null)
                  TdPill(
                    label: NightVitalsCopy.avgAsleep(avg),
                    icon: TdIcons.heart,
                    size: PillSize.action,
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 30,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  controller.hrMinClock == null
                      ? NightVitalsCopy.nothingAsleep
                      : NightVitalsCopy.lowestAt(controller.hrMinClock!),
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
        ],
      ),
    );
  }
}

class _NoNightHero extends StatelessWidget {
  const _NoNightHero({required this.controller});

  final NightVitalsController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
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
            height: 88,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const _PendingNumber(width: 80),
                Container(
                  foregroundDecoration: BoxDecoration(
                    border: Border.all(color: td.df),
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
          ),
          SizedBox(
            height: 30,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  NightVitalsCopy.nothingAsleep,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsLabel,
                    fontWeight: TdWeight.fwRegular,
                    color: td.mut,
                  ),
                ),
                const TdHandNote(NightVitalsCopy.strapOff),
              ],
            ),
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
    return SizedBox(
      height: 15,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            caption,
            maxLines: 1,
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
            maxLines: 1,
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
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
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
          _Legend(color: td.dg, label: NightVitalsCopy.heartRateLegend),
          _Chart(
            height: 96,
            points: controller.hrSeries,
            color: td.dg,
            lowAt: controller.hrMinAt,
          ),
          _Legend(color: td.df, label: NightVitalsCopy.breathingLegend),
          _Chart(height: 56, points: controller.breathSeries, color: td.df),
          SizedBox(
            height: 13,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final clock in _axisClocks())
                  Text(
                    clock ?? NightVitalsCopy.dash,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsXs,
                      fontWeight: TdWeight.fwRegular,
                      color: td.dim,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<String?> _axisClocks() {
    final start = controller.sleepStart;
    final end = controller.sleepEnd;
    if (start == null || end == null) {
      return const [null, null, null, null];
    }
    final span = end.difference(start);
    return [
      for (var index = 0; index < 4; index++)
        _clock(
          start.add(Duration(minutes: (span.inMinutes * index / 3).round())),
        ),
    ];
  }

  static final DateFormat _clockFormat = DateFormat('HH:mm');

  static String _clock(DateTime instant) =>
      _clockFormat.format(istWallClock(instant));
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 15,
      child: Row(
        spacing: TdSize.sp6,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
          Text(
            label,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsSm,
              fontWeight: TdWeight.fwRegular,
              color: context.td.mut,
            ),
          ),
        ],
      ),
    );
  }
}

class _Chart extends StatelessWidget {
  const _Chart({
    required this.height,
    required this.points,
    required this.color,
    this.lowAt,
  });

  final double height;
  final List<NightVitalsPoint> points;
  final Color color;
  final DateTime? lowAt;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(TdSize.rLg),
      child: Container(
        height: height,
        color: context.td.well,
        child: CustomPaint(
          painter: _ChartPainter(
            points: points,
            color: color,
            accent: context.td.ac,
            lowAt: lowAt,
          ),
        ),
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  const _ChartPainter({
    required this.points,
    required this.color,
    required this.accent,
    this.lowAt,
  });

  final List<NightVitalsPoint> points;
  final Color color;
  final Color accent;
  final DateTime? lowAt;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final values = [for (final point in points) point.value];
    var min = values.reduce(math.min);
    var max = values.reduce(math.max);
    final padding = (max - min) * 0.14;
    min -= padding;
    max += padding;
    if (max == min) {
      max += 1;
      min -= 1;
    }
    final first = points.first.ts;
    final last = points.last.ts;
    final span = last.difference(first).inSeconds.toDouble();
    Offset at(NightVitalsPoint point) {
      final x = span == 0
          ? size.width / 2
          : point.ts.difference(first).inSeconds / span * size.width;
      final y = size.height - (point.value - min) / (max - min) * size.height;
      return Offset(x, y);
    }

    final path = Path();
    final offsets = [for (final point in points) at(point)];
    path.moveTo(offsets.first.dx, offsets.first.dy);
    for (var index = 1; index < offsets.length; index++) {
      final previous = offsets[index - 1];
      final current = offsets[index];
      final middle = Offset(
        (previous.dx + current.dx) / 2,
        (previous.dy + current.dy) / 2,
      );
      path.quadraticBezierTo(previous.dx, previous.dy, middle.dx, middle.dy);
    }
    path.lineTo(offsets.last.dx, offsets.last.dy);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    final time = lowAt;
    if (time == null) return;
    final nearest = points.reduce(
      (a, b) =>
          a.ts.difference(time).abs() < b.ts.difference(time).abs() ? a : b,
    );
    final center = at(nearest);
    canvas.drawCircle(
      center,
      12,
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
      old.color != color ||
      old.accent != accent ||
      old.lowAt != lowAt;
}

class _Signals extends StatelessWidget {
  const _Signals({required this.controller, required this.hasNightHr});

  final NightVitalsController controller;
  final bool hasNightHr;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: TdSize.sp8,
      children: [
        Expanded(
          child: _SignalTile(
            label: NightVitalsCopy.signalAvgHr,
            value: hasNightHr && controller.hrAvgAsleep != null
                ? controller.hrAvgAsleep!.toString()
                : NightVitalsCopy.dash,
            faded: !hasNightHr,
          ),
        ),
        Expanded(
          child: _SignalTile(
            label: NightVitalsCopy.signalBreath,
            value: hasNightHr && controller.breathMean != null
                ? NightVitalsCopy.figure(controller.breathMean!)
                : NightVitalsCopy.dash,
            faded: !hasNightHr,
          ),
        ),
        Expanded(
          child: _SignalTile(
            label: NightVitalsCopy.signalHrv,
            value: hasNightHr && controller.hrv != null
                ? NightVitalsCopy.figure(controller.hrv!)
                : NightVitalsCopy.dash,
            faded: !hasNightHr,
          ),
        ),
      ],
    );
  }
}

class _SignalTile extends StatelessWidget {
  const _SignalTile({
    required this.label,
    required this.value,
    required this.faded,
  });

  final String label;
  final String value;
  final bool faded;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      height: 57,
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
              border: Border.all(color: td.df),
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
            value,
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
    );
  }
}

class _NoNightCard extends StatelessWidget {
  const _NoNightCard({required this.controller});

  final NightVitalsController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final start = controller.sleepStartClock;
    final end = controller.sleepEndClock;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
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
          _Legend(color: td.df, label: NightVitalsCopy.heartRateLegend),
          _EmptyChart(
            height: 96,
            label: NightVitalsCopy.noHeartData,
            color: td.well,
          ),
          _EmptyChart(
            height: 56,
            label: NightVitalsCopy.noBreathingLine,
            color: td.well,
          ),
        ],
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
    final td = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: const Column(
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
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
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
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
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
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp18,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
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
              height: 50,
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
