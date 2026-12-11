// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/week_summary.dart';
import 'package:heliolytics/app/modules/today/controllers/check_in_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_copy.dart';
import 'package:heliolytics/app/modules/today/views/today_moments_copy.dart';
import 'package:heliolytics/app/modules/today/views/today_parts.dart';

const EdgeInsets _pairPadding = EdgeInsets.symmetric(
  vertical: TdSize.sp11,
  horizontal: TdSize.sp12,
);

/// The ENERGY row: the current level, the bar, and what the day used.
class MomentsEnergyCard extends StatelessWidget {
  const MomentsEnergyCard({
    super.key,
    required this.value,
    this.usedSinceWaking,
    this.usedByWorkout,
  });

  final int? value;

  /// `Used 22 since waking`; null while the day has no drain to name.
  final int? usedSinceWaking;

  /// `Run used 18`; wins over [usedSinceWaking].
  final int? usedByWorkout;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final right = usedByWorkout != null
        ? 'Run used $usedByWorkout'
        : usedSinceWaking != null
        ? 'Used $usedSinceWaking since waking'
        : null;
    return TodayCard(
      height: TdSize.sp40 + TdSize.sp22,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp14,
      ),
      gap: TdSize.sp6,
      children: [
        SizedBox(
          height: TdSize.sp14,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                spacing: TdSize.sp6,
                children: [
                  Icon(TdIcons.batteryMedium, size: TdSize.sp14, color: td.acx),
                  const TodayCaption(TodayMomentsCopy.energy),
                ],
              ),
              if (right != null)
                Text(right, style: todaySans(size: TdSize.fsXs, color: td.mut)),
            ],
          ),
        ),
        SizedBox(
          height: TdSize.sp22,
          child: Row(
            spacing: TdSize.sp10,
            children: [
              Text(
                value == null ? TodayCopy.dash : '$value',
                style: todaySans(
                  size: TdSize.fsH3,
                  weight: TdWeight.fwBold,
                  color: td.ink,
                  letterSpacing: -0.6,
                  height: 1,
                ),
              ),
              Expanded(child: MomentsEnergyBar(value: value)),
            ],
          ),
        ),
      ],
    );
  }
}

/// The 6 px energy bar: the level in accent, the rest in the well.
class MomentsEnergyBar extends StatelessWidget {
  const MomentsEnergyBar({super.key, required this.value});

  final int? value;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final level = (value ?? 0).clamp(0, 100).toDouble();
    return SizedBox(
      height: TdSize.sp6,
      child: Row(
        spacing: TdSize.sp3,
        children: [
          Expanded(
            flex: math.max(level.round(), 1),
            child: Container(
              decoration: BoxDecoration(
                color: td.ac,
                borderRadius: BorderRadius.circular(TdSize.rBarLg),
              ),
            ),
          ),
          if (level < 100)
            Expanded(
              flex: math.max((100 - level).round(), 1),
              child: Container(
                decoration: BoxDecoration(
                  color: td.well,
                  borderRadius: BorderRadius.circular(TdSize.rBarLg),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The full-width STEPS card: the total, a caption and the hourly dots.
class MomentsStepsCard extends StatelessWidget {
  const MomentsStepsCard({
    super.key,
    required this.total,
    required this.goal,
    required this.hourly,
    this.caption,
    this.goalMet = false,
    this.asOf,
    this.height = TdSize.sp64 + TdSize.sp24 + TdSize.sp5,
  });

  final int? total;
  final int? goal;
  final List<int> hourly;
  final String? caption;
  final bool goalMet;
  final DateTime? asOf;

  /// The night frame draws the same card 6 px taller.
  final double height;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TodayCard(
      height: height,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp14,
      ),
      gap: TdSize.sp6,
      children: [
        SizedBox(
          height: (TdSize.sp18 + TdSize.sp1),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const TodayCaption(TodayMomentsCopy.steps),
              if (goalMet)
                const _MomentChip(
                  label: TodayMomentsCopy.goalMet,
                  icon: TdIcons.check,
                )
              else
                Text(
                  '${TodayMomentsCopy.goalPrefix} ${TodayMomentsCopy.grouped(goal)}',
                  style: todaySans(size: TdSize.fsXs, color: td.mut),
                ),
            ],
          ),
        ),
        SizedBox(
          height: TdSize.sp22,
          child: Row(
            spacing: TdSize.sp8,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                TodayMomentsCopy.grouped(total),
                style: todaySans(
                  size: TdSize.fsH3,
                  weight: TdWeight.fwBold,
                  color: td.ink,
                  letterSpacing: -0.6,
                  height: 1,
                ),
              ),
              if (caption != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: TdSize.sp2),
                  child: Text(
                    caption!,
                    style: todaySans(size: TdSize.fsTiny, color: td.mut),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(
          height: TdSize.sp20,
          child: _HourStrip(
            hourly: hourly,
            asOf: asOf,
            columns: 14,
            dotSize: TdSize.sp5,
            maxDots: 3,
          ),
        ),
      ],
    );
  }
}

/// The half-width STEPS card: the total, the hourly dots and the goal.
class MomentsStepsPairCard extends StatelessWidget {
  const MomentsStepsPairCard({
    super.key,
    required this.total,
    required this.goal,
    required this.hourly,
    required this.goalMet,
    this.asOf,
  });

  final int? total;
  final int? goal;
  final List<int> hourly;
  final bool goalMet;
  final DateTime? asOf;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TodayCard(
      height: TdSize.sp64 + TdSize.sp40 + TdSize.sp6,
      padding: _pairPadding,
      gap: TdSize.sp5,
      spaceBetween: true,
      children: [
        SizedBox(
          height: TdSize.sp13,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const TodayCaption(TodayMomentsCopy.steps),
              if (goalMet)
                const _MomentChip(label: TodayMomentsCopy.goalMet),
            ],
          ),
        ),
        Text(
          TodayMomentsCopy.grouped(total),
          style: todaySans(
            size: TdSize.fsH3,
            weight: TdWeight.fwBold,
            color: td.ink,
            letterSpacing: -0.6,
            height: 1,
          ),
        ),
        SizedBox(
          height: TdSize.sp26,
          child: _HourStrip(
            hourly: hourly,
            asOf: asOf,
            columns: 11,
            dotSize: TdSize.sp5,
          ),
        ),
        Text(
          '${TodayMomentsCopy.goalPrefix} ${TodayMomentsCopy.grouped(goal)}',
          style: todaySans(size: TdSize.fsTiny, color: td.mut),
        ),
      ],
    );
  }
}

/// The hourly dots: one column per hour, up to four dots tall.
class _HourStrip extends StatelessWidget {
  const _HourStrip({
    required this.hourly,
    required this.columns,
    required this.dotSize,
    this.asOf,
    this.maxDots = 4,
  });

  final List<int> hourly;
  final int columns;
  final double dotSize;
  final DateTime? asOf;
  final int maxDots;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final end = (asOf ?? DateTime.now()).toUtc().hour;
    final values = <int>[];
    for (var index = 0; index < columns; index++) {
      final hour = end - (columns - 1 - index);
      values.add(hour < 0 ? 0 : (hour < hourly.length ? hourly[hour] : 0));
    }
    final maxValue = values.fold<int>(0, math.max);
    return Row(
      spacing: TdSize.sp3,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final value in values)
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.end,
              spacing: TdSize.sp2,
              children: [
                for (var dot = 0;
                    dot < _height(value, maxValue, maxDots);
                    dot++)
                  Container(
                    width: dotSize,
                    height: dotSize,
                    decoration: BoxDecoration(
                      color: dot == _height(value, maxValue, maxDots) - 1
                          ? (value > 0 ? td.dg : td.well)
                          : td.dg,
                      shape: BoxShape.circle,
                    ),
                  ),
                if (_height(value, maxValue, maxDots) == 0)
                  Container(
                    width: dotSize,
                    height: dotSize,
                    decoration: BoxDecoration(
                      color: td.well,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  static int _height(int value, int maxValue, int maxDots) {
    if (value <= 0 || maxValue <= 0) return 0;
    return (value * maxDots / maxValue).ceil().clamp(1, maxDots);
  }
}

/// The LAST NIGHT card as the page's pair draws it: score chip, length, stage
/// strip and the clock span.
class MomentsLastNightCard extends StatelessWidget {
  const MomentsLastNightCard({
    super.key,
    required this.session,
    this.score,
    this.height = TdSize.sp64 + TdSize.sp40 + TdSize.sp6,
  });

  final SleepSession? session;
  final int? score;

  /// The page's pair draws 110; the waking page's full card draws 85.
  final double height;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final night = session;
    final full = height < TdSize.sp64 + TdSize.sp40 + TdSize.sp6;
    return TodayCard(
      height: height,
      padding: full
          ? const EdgeInsets.symmetric(
              vertical: TdSize.sp10,
              horizontal: TdSize.sp14,
            )
          : _pairPadding,
      gap: TdSize.sp5,
      spaceBetween: true,
      children: [
        SizedBox(
          height: (TdSize.sp18 + TdSize.sp1),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const TodayCaption(TodayMomentsCopy.lastNight),
              if (score != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: TdSize.sp6,
                    vertical: TdSize.sp3,
                  ),
                  decoration: BoxDecoration(
                    color: td.well,
                    borderRadius: BorderRadius.circular(TdSize.rPill),
                  ),
                  child: Text(
                    '$score',
                    style: todaySans(
                      size: TdSize.fsXs,
                      weight: TdWeight.fwBold,
                      color: td.ink,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (full)
          SizedBox(
            height: TdSize.sp22,
            child: Row(
              spacing: TdSize.sp8,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  night == null
                      ? TodayCopy.dash
                      : TodayMomentsCopy.duration(night.totalMins),
                  style: todaySans(
                    size: TdSize.fsH3,
                    weight: TdWeight.fwBold,
                    color: td.ink,
                    letterSpacing: -0.6,
                    height: 1,
                  ),
                ),
                if (night != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: TdSize.sp2),
                    child: Text(
                      '${TodayMomentsCopy.span(night.startedAt, night.endedAt)}'
                      ' · ${TodayMomentsCopy.stick}',
                      style: todaySans(size: TdSize.fsTiny, color: td.mut),
                    ),
                  ),
              ],
            ),
          )
        else
          Text(
            night == null
                ? TodayCopy.dash
                : TodayMomentsCopy.duration(night.totalMins),
            style: todaySans(
              size: TdSize.fsH3,
              weight: TdWeight.fwBold,
              color: td.ink,
              letterSpacing: -0.6,
              height: 1,
            ),
          ),
        SizedBox(
          height: TdSize.sp14,
          child: _StageStrip(session: night),
        ),
        if (!full)
          Text(
            night == null
                ? ''
                : TodayMomentsCopy.span(night.startedAt, night.endedAt),
            style: todaySans(size: TdSize.fsTiny, color: td.mut),
          ),
      ],
    );
  }
}

/// The LAST NIGHT row: one line that opens the night's page.
class MomentsLastNightRow extends StatelessWidget {
  const MomentsLastNightRow({
    super.key,
    required this.session,
    this.score,
    this.onTap,
  });

  final SleepSession? session;
  final int? score;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: TodayCard(
        height: TdSize.sp18 + TdSize.sp20 + TdSize.sp1,
        padding: const EdgeInsets.symmetric(
          vertical: TdSize.sp12,
          horizontal: TdSize.sp14,
        ),
        stretch: false,
        children: [
          Row(
            spacing: TdSize.sp8,
            children: [
              Icon(TdIcons.moon, size: TdSize.sp14, color: td.acx),
              const TodayCaption(TodayMomentsCopy.lastNight),
              const Spacer(),
              Text(
                TodayMomentsCopy.lastNightValue(score, session?.totalMins),
                style: todaySans(
                  size: TdSize.fsSm,
                  weight: TdWeight.fwBold,
                  color: td.ink,
                ),
              ),
              Icon(TdIcons.chevronRight, size: TdSize.sp14, color: td.mut),
            ],
          ),
        ],
      ),
    );
  }
}

/// The sleep stage strip: light, deep, REM and awake bars of one night.
class _StageStrip extends StatelessWidget {
  const _StageStrip({required this.session});

  final SleepSession? session;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final night = session;
    if (night == null || night.totalMins == 0) {
      return Container(
        decoration: BoxDecoration(
          color: td.well,
          borderRadius: BorderRadius.circular(TdSize.rHair),
        ),
      );
    }
    final stages = <(int, Color, double)>[
      (night.lightMins, td.well, TdSize.sp5),
      (night.deepMins, td.dg, TdSize.sp14),
      (night.remMins, td.df, TdSize.sp9),
      (night.lightMins, td.well, TdSize.sp5),
      (night.wakeMins, td.ac, TdSize.sp14),
      (night.deepMins, td.dg, TdSize.sp14),
      (night.remMins, td.df, TdSize.sp9),
      (night.lightMins, td.well, TdSize.sp5),
      (night.wakeMins, td.ac, TdSize.sp14),
      (night.remMins, td.df, TdSize.sp9),
    ];
    return Row(
      spacing: TdSize.sp2,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final stage in stages)
          if (stage.$1 > 0)
            Expanded(
              flex: stage.$1,
              child: Container(
                height: stage.$3,
                decoration: BoxDecoration(
                  color: stage.$2,
                  borderRadius: BorderRadius.circular(TdSize.rHair),
                ),
              ),
            ),
      ],
    );
  }
}

/// The HEART RATE card: the latest reading, its line and resting rate.
class MomentsHeartRateCard extends StatelessWidget {
  const MomentsHeartRateCard({
    super.key,
    required this.value,
    required this.resting,
    this.samples = const [],
  });

  final int? value;
  final int? resting;
  final List<double?> samples;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TodayCard(
      height: TdSize.sp64 + TdSize.sp40 + TdSize.sp6,
      padding: _pairPadding,
      gap: TdSize.sp5,
      spaceBetween: true,
      children: [
        SizedBox(
          height: TdSize.sp13,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const TodayCaption(TodayMomentsCopy.heartRate),
              Text(
                TodayMomentsCopy.latest,
                style: todaySans(size: TdSize.fsXs, color: td.mut),
              ),
            ],
          ),
        ),
        SizedBox(
          height: TdSize.sp22,
          child: Row(
            spacing: TdSize.sp4,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value == null ? TodayCopy.dash : '$value',
                style: todaySans(
                  size: TdSize.fsH3,
                  weight: TdWeight.fwBold,
                  color: td.ink,
                  letterSpacing: -0.6,
                  height: 1,
                ),
              ),
              Text(
                TodayMomentsCopy.bpm,
                style: todaySans(size: TdSize.fsTiny, color: td.mut),
              ),
            ],
          ),
        ),
        Container(
          height: TdSize.sp24,
          decoration: BoxDecoration(
            color: td.well,
            borderRadius: BorderRadius.circular(TdSize.r8),
          ),
          child: CustomPaint(
            painter: _SparkPainter(
              samples: samples,
              color: td.ink,
            ),
            size: const Size(double.infinity, TdSize.sp24),
          ),
        ),
        Text(
          resting == null
              ? ''
              : 'Resting $resting',
          style: todaySans(size: TdSize.fsTiny, color: td.mut),
        ),
      ],
    );
  }
}

class _SparkPainter extends CustomPainter {
  const _SparkPainter({required this.samples, required this.color});

  final List<double?> samples;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final values = samples.whereType<double>().toList();
    if (values.length < 2) return;
    final min = values.reduce(math.min);
    final max = values.reduce(math.max);
    final span = max - min;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    final path = Path();
    for (var index = 0; index < values.length; index++) {
      final x = index / (values.length - 1) * size.width;
      final y = span == 0
          ? size.height / 2
          : size.height - (values[index] - min) / span * size.height * 0.8;
      if (index == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_SparkPainter oldDelegate) =>
      oldDelegate.samples != samples || oldDelegate.color != color;
}

/// The LOAD card: the training load, the week's bars and the usual line.
class MomentsLoadCard extends StatelessWidget {
  const MomentsLoadCard({super.key, required this.bars, required this.value});

  final List<double?> bars;
  final double? value;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final shown = bars.isEmpty ? const <double?>[null] : bars;
    final max = shown.whereType<double>().fold<double>(0, math.max);
    return TodayCard(
      height: TdSize.sp64 + TdSize.sp40 + TdSize.sp6,
      padding: _pairPadding,
      gap: TdSize.sp5,
      spaceBetween: true,
      children: [
        SizedBox(
          height: TdSize.sp13,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const TodayCaption(TodayMomentsCopy.load),
              Icon(TdIcons.trendingUp, size: TdSize.sp13, color: td.acx),
            ],
          ),
        ),
        Row(
          spacing: TdSize.sp4,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              TodayCopy.loadValue(value),
              style: todaySans(
                size: TdSize.fsH3,
                weight: TdWeight.fwBold,
                color: td.ink,
                letterSpacing: -0.6,
                height: 1,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: TdSize.sp1),
              child: Text(
                TodayMomentsCopy.trimp,
                style: todaySans(size: TdSize.fsTiny, color: td.mut),
              ),
            ),
          ],
        ),
        SizedBox(
          height: TdSize.sp22,
          child: Row(
            spacing: TdSize.sp2,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var index = 0; index < shown.length; index++)
                Expanded(
                  child: Container(
                    height: max == 0
                        ? TdSize.sp4
                        : TdSize.sp4 + (shown[index] ?? 0) / max * TdSize.sp18,
                    decoration: BoxDecoration(
                      color: index == shown.length - 1 ? td.ac : td.df,
                      borderRadius: BorderRadius.circular(TdSize.rBar),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Text(
          (value ?? 0) >= 10
              ? TodayMomentsCopy.aboveUsual
              : TodayMomentsCopy.belowUsual,
          style: todaySans(size: TdSize.fsTiny, color: td.mut),
        ),
      ],
    );
  }
}

/// The TO RECOVER card: the ring and the time the body is ready.
class MomentsToRecoverCard extends StatelessWidget {
  const MomentsToRecoverCard({
    super.key,
    required this.readyAt,
    required this.recovered,
    this.hoursLeft,
  });

  final DateTime? readyAt;
  final bool recovered;
  final int? hoursLeft;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    const progress = 0.66;
    return TodayCard(
      height: TdSize.sp64 + TdSize.sp40 + TdSize.sp6,
      padding: _pairPadding,
      gap: TdSize.sp5,
      spaceBetween: true,
      children: [
        const SizedBox(
          height: TdSize.sp13,
          child: Row(children: [TodayCaption(TodayMomentsCopy.toRecover)]),
        ),
        SizedBox(
          height: (TdSize.sp40 + TdSize.sp4),
          child: Row(
            spacing: TdSize.sp10,
            children: [
              SizedBox(
                width: (TdSize.sp40 + TdSize.sp4),
                height: (TdSize.sp40 + TdSize.sp4),
                child: CustomPaint(
                  painter: _RingPainter(progress: progress, colors: td),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: TdSize.sp2,
                children: [
                  Text(
                    TodayMomentsCopy.readyBy,
                    style: todaySans(size: TdSize.fsTiny, color: td.mut),
                  ),
                  Text(
                    recovered
                        ? TodayMomentsCopy.now
                        : readyAt == null
                        ? TodayCopy.dash
                        : TodayMomentsCopy.clock(readyAt!),
                    style: todaySans(
                      size: TdSize.fsValue,
                      weight: TdWeight.fwBold,
                      color: td.ink,
                      letterSpacing: -0.6,
                      height: 1,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Text(
          recovered
              ? TodayMomentsCopy.recovered
              : hoursLeft == null
              ? ''
              : 'About ${hoursLeft}h to go',
          style: todaySans(size: TdSize.fsTiny, color: td.mut),
        ),
      ],
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.progress, required this.colors});

  final double progress;
  final TdColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final td = colors;
    final rect = Offset.zero & size;
    final track = Paint()
      ..color = td.well
      ..style = PaintingStyle.fill;
    canvas.drawOval(rect, track);
    if (progress <= 0) return;
    final fill = Paint()
      ..color = td.dg
      ..style = PaintingStyle.stroke
      ..strokeWidth = TdSize.sp5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      rect.deflate(TdSize.sp5 / 2),
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      fill,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.colors != colors;
}

/// The RECOVERY card: the score, its verdict and the usual band.
class MomentsRecoveryCard extends StatelessWidget {
  const MomentsRecoveryCard({
    super.key,
    required this.score,
    required this.verdict,
    required this.dots,
  });

  final int? score;
  final String? verdict;
  final List<bool> dots;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return TodayCard(
      height: TdSize.sp64 + TdSize.sp40 + TdSize.sp6,
      padding: _pairPadding,
      gap: TdSize.sp5,
      spaceBetween: true,
      children: [
        SizedBox(
          height: TdSize.sp13,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const TodayCaption(TodayCopy.recovery),
              Icon(TdIcons.arrowUpRight, size: TdSize.sp13, color: td.acx),
            ],
          ),
        ),
        SizedBox(
          height: TdSize.sp22,
          child: Row(
            spacing: TdSize.sp4,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                score == null ? TodayCopy.dash : '$score',
                style: todaySans(
                  size: TdSize.fsH3,
                  weight: TdWeight.fwBold,
                  color: td.ink,
                  letterSpacing: -0.6,
                  height: 1,
                ),
              ),
              if (verdict != null)
                Text(
                  verdict!,
                  style: todaySans(size: TdSize.fsTiny, color: td.mut),
                ),
            ],
          ),
        ),
        SizedBox(
          height: TdSize.sp10,
          child: Row(
            spacing: TdSize.sp6,
            children: [
              for (var index = 0; index < dots.length; index++)
                Container(
                  width: TdSize.sp10,
                  height: TdSize.sp10,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: dots[index]
                        ? (index == dots.length - 1 ? td.ac : td.dg)
                        : null,
                    border: dots[index]
                        ? null
                        : Border.all(
                            color: td.df,
                            width: TdSize.rHair,
                            strokeAlign: BorderSide.strokeAlignCenter,
                          ),
                  ),
                ),
            ],
          ),
        ),
        Text(
          TodayMomentsCopy.aboveUsual,
          style: todaySans(size: TdSize.fsTiny, color: td.mut),
        ),
      ],
    );
  }
}

/// The YOUR WEEK card: seven goal rings and last week's line.
class MomentsYourWeekCard extends StatelessWidget {
  const MomentsYourWeekCard({super.key, required this.week});

  final WeekSummary? week;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final days = week?.days ?? const <WeekSummaryDay>[];
    final goalDays = days.where((day) => day.goalMet ?? false).length;
    return TodayCard(
      height: TdSize.sp20 + TdSize.sp64 + (TdSize.sp18 + TdSize.sp1),
      gap: TdSize.sp8,
      children: [
        SizedBox(
          height: TdSize.sp13,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const TodayCaption(TodayMomentsCopy.yourWeek),
              Text(
                TodayMomentsCopy.weekOf,
                style: todaySans(
                  size: TdSize.fsXs,
                  weight: TdWeight.fwBold,
                  color: td.mut,
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: (TdSize.sp40 + TdSize.sp1),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var index = 0; index < 7; index++)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: TdSize.sp4,
                  children: [
                    SizedBox(
                      width: TdSize.sp26,
                      height: TdSize.sp26,
                      child: CustomPaint(
                        painter: _WeekRingPainter(
                          done: index < days.length &&
                              (days[index].goalMet ?? false),
                          colors: td,
                        ),
                      ),
                    ),
                    Text(
                      const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][index],
                      style: todaySans(
                        size: TdSize.fsTiny,
                        weight: index == 0
                            ? TdWeight.fwBold
                            : TdWeight.fwRegular,
                        color: index == 0 ? td.ink : td.mut,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        Text(
          TodayMomentsCopy.lastWeekLine(goalDays),
          style: todaySans(size: TdSize.fsXs, color: td.mut),
        ),
      ],
    );
  }
}

class _WeekRingPainter extends CustomPainter {
  const _WeekRingPainter({required this.done, required this.colors});

  final bool done;
  final TdColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final td = colors;
    final rect = Offset.zero & size;
    canvas.drawOval(
      rect,
      Paint()
        ..color = td.well
        ..style = PaintingStyle.fill,
    );
    canvas.drawOval(
      rect.deflate(TdSize.sp2),
      Paint()
        ..color = done ? td.ac : td.well
        ..style = PaintingStyle.stroke
        ..strokeWidth = done ? TdSize.sp3 : TdSize.sp2,
    );
  }

  @override
  bool shouldRepaint(_WeekRingPainter oldDelegate) =>
      oldDelegate.done != done || oldDelegate.colors != colors;
}

/// The check-in card: the Feel scale with its five states and the compact
/// dimmed row an old answer turns into.
class MomentsCheckInCard extends StatelessWidget {
  const MomentsCheckInCard({super.key, required this.controller});

  final CheckInController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final phase = controller.phase;
      if (phase == CheckInPhase.doneAndDimmed) {
        return MomentsCheckInDone(
          score: controller.score,
          answeredAt: controller.answeredAt,
        );
      }
      return _scaleCard(context, phase);
    });
  }

  Widget _scaleCard(BuildContext context, CheckInPhase phase) {
    final score = controller.score;
    return TodayCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp10,
        horizontal: TdSize.sp14,
      ),
      gap: TdSize.sp6,
      children: [
        SizedBox(
          height: phase == CheckInPhase.editAnswer ||
                  phase == CheckInPhase.saveFailed
              ? (TdSize.sp16 + TdSize.sp1)
              : TdSize.sp13,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const TodayCaption(TodayMomentsCopy.checkInCaption),
              _HeadAction(phase: phase, controller: controller),
            ],
          ),
        ),
        SizedBox(
          height: (TdSize.sp40 + TdSize.sp3),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final choice in TodayMomentsCopy.scale)
                _Choice(
                  score: choice.$1,
                  label: choice.$2,
                  selected: score == choice.$1,
                  stored: controller.checkIn.value?.score == choice.$1,
                  phase: phase,
                  onTap: () => _tap(choice.$1, phase),
                ),
            ],
          ),
        ),
      ],
    );
  }

  void _tap(int value, CheckInPhase phase) {
    if (phase == CheckInPhase.editAnswer) {
      controller.selected.value = value;
      return;
    }
    if (phase == CheckInPhase.saving) return;
    if (phase == CheckInPhase.saveFailed) {
      controller.selected.value = value;
      controller.retry();
      return;
    }
    controller.answer(value);
  }
}

class _HeadAction extends StatelessWidget {
  const _HeadAction({required this.phase, required this.controller});

  final CheckInPhase phase;
  final CheckInController controller;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final answeredAt = controller.answeredAt;
    return switch (phase) {
      CheckInPhase.howDoYouFeel => Text(
        TodayMomentsCopy.notScored,
        style: todaySans(size: TdSize.fsXs, color: td.mut),
      ),
      CheckInPhase.answered => Row(
        spacing: TdSize.sp8,
        children: [
          Text(
            answeredAt == null
                ? ''
                : '${TodayMomentsCopy.savedPrefix} ${TodayMomentsCopy.clock(answeredAt)}',
            style: todaySans(size: TdSize.fsXs, color: td.mut),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: controller.beginEdit,
            child: Text(
              TodayMomentsCopy.edit,
              style: todaySans(
                size: TdSize.fsXs,
                weight: TdWeight.fwBold,
                color: td.acx,
              ),
            ),
          ),
        ],
      ),
      CheckInPhase.editAnswer => Row(
        spacing: TdSize.sp8,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: controller.cancelEdit,
            child: Text(
              TodayMomentsCopy.cancel,
              style: todaySans(size: TdSize.fsXs, color: td.mut),
            ),
          ),
          _MomentChip(
            label: TodayMomentsCopy.save,
            height: (TdSize.sp16 + TdSize.sp1),
            onTap: controller.save,
          ),
        ],
      ),
      CheckInPhase.saveFailed => Row(
        spacing: TdSize.sp8,
        children: [
          Icon(TdIcons.cloudOff, size: TdSize.sp12, color: td.ink),
          Text(
            TodayMomentsCopy.notSaved,
            style: todaySans(
              size: TdSize.fsXs,
              weight: TdWeight.fwBold,
              color: td.ink,
            ),
          ),
          _MomentChip(
            label: TodayMomentsCopy.retry,
            icon: TdIcons.rotateCw,
            height: (TdSize.sp16 + TdSize.sp1),
            onTap: controller.retry,
          ),
        ],
      ),
      CheckInPhase.saving => Text(
        TodayMomentsCopy.saving,
        style: todaySans(size: TdSize.fsXs, color: td.mut),
      ),
      CheckInPhase.offlineQueued => Row(
        spacing: TdSize.sp8,
        children: [
          Icon(TdIcons.wifiOff, size: TdSize.sp12, color: td.mut),
          Text(
            TodayMomentsCopy.sendsWhenOnline,
            style: todaySans(size: TdSize.fsXs, color: td.mut),
          ),
        ],
      ),
      CheckInPhase.doneAndDimmed => const SizedBox.shrink(),
    };
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.score,
    required this.label,
    required this.selected,
    required this.stored,
    required this.phase,
    required this.onTap,
  });

  final int score;
  final String label;
  final bool selected;
  final bool stored;
  final CheckInPhase phase;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final saving = phase == CheckInPhase.saving;
    final editing = phase == CheckInPhase.editAnswer;
    final filled = selected && phase != CheckInPhase.saving;
    final waiting = selected && saving;
    final previous = editing && stored && !selected;
    final border = filled
        ? td.ac
        : waiting
        ? td.acx
        : previous
        ? td.ink
        : td.dl;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: TdSize.sp40 + TdSize.sp8,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: TdSize.sp4,
          children: [
            Container(
              width: TdSize.sp28,
              height: TdSize.sp28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: filled ? td.ac : null,
                borderRadius: BorderRadius.circular(TdSize.rTile),
                border: Border.all(
                  color: border,
                  width: TdSize.rHair,
                  strokeAlign: BorderSide.strokeAlignCenter,
                ),
              ),
              child: Text(
                '$score',
                style: todaySans(
                  size: TdSize.fsSm,
                  weight: TdWeight.fwBold,
                  color: filled ? td.onac : td.mut,
                ),
              ),
            ),
            Text(
              label,
              style: todaySans(
                size: TdSize.fsTiny,
                weight: selected ? TdWeight.fwBold : TdWeight.fwRegular,
                color: selected ? td.ink : td.mut,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The compact check-in row an answer older than 90 minutes turns into.
class MomentsCheckInDone extends StatelessWidget {
  const MomentsCheckInDone({
    super.key,
    required this.score,
    required this.answeredAt,
  });

  final int? score;
  final DateTime? answeredAt;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    final value = score == null
        ? ''
        : '${TodayMomentsCopy.scaleLabel(score!)}'
              '${answeredAt == null ? '' : ' · ${TodayMomentsCopy.clock(answeredAt!)}'}';
    return TodayCard(
      height: TdSize.sp18 + TdSize.sp20 + TdSize.sp1,
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp12,
        horizontal: TdSize.sp14,
      ),
      stretch: false,
      children: [
        Row(
          spacing: TdSize.sp8,
          children: [
            Icon(TdIcons.smile, size: TdSize.sp14, color: td.acx),
            const TodayCaption(TodayMomentsCopy.youFeltCaption),
            const Spacer(),
            Text(
              value,
              style: todaySans(
                size: TdSize.fsSm,
                weight: TdWeight.fwBold,
                color: td.ink,
              ),
            ),
          ],
        ),
      ],
    );
  }
}


/// The accent status chip the moments cards draw: a 19 px pill, or 17 px in
/// the check-in head.
class _MomentChip extends StatelessWidget {
  const _MomentChip({
    required this.label,
    this.icon,
    this.height = (TdSize.sp18 + TdSize.sp1),
    this.onTap,
  });

  final String label;
  final IconData? icon;
  final double height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: TdSize.sp8),
        decoration: BoxDecoration(
          color: td.ac,
          borderRadius: BorderRadius.circular(TdSize.rPill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: TdSize.sp4,
          children: [
            if (icon != null)
              Icon(icon, size: TdSize.sp11, color: td.onac),
            Text(
              label,
              style: todaySans(
                size: TdSize.fsXs,
                weight: TdWeight.fwBold,
                color: td.onac,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
