// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:dotted_border/dotted_border.dart';

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/hr_detail.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_copy.dart';

/// The heart rate from [reach] before [end] to [reach] after it, with the end
/// marked in the middle.
class WorkoutDropChart extends StatelessWidget {
  const WorkoutDropChart({
    super.key,
    required this.trace,
    required this.end,
    required this.reach,
  });

  /// The readings in time order; never empty.
  final List<HrPoint> trace;
  final DateTime end;
  final Duration reach;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: TdSize.sp40,
      child: CustomPaint(
        painter: WorkoutDropPainter(
          trace: trace,
          end: end,
          reach: reach,
          line: context.td.acx,
          mark: context.td.line,
          dot: context.td.ac,
        ),
      ),
    );
  }
}

class WorkoutDropPainter extends CustomPainter {
  const WorkoutDropPainter({
    required this.trace,
    required this.end,
    required this.reach,
    required this.line,
    required this.mark,
    required this.dot,
  });

  final List<HrPoint> trace;
  final DateTime end;
  final Duration reach;
  final Color line;
  final Color mark;
  final Color dot;

  /// Where each reading of [trace] sits on a canvas of [size].
  List<Offset> points(Size size) {
    final low = trace.map((point) => point.bpm).reduce(math.min);
    final spread = trace.map((point) => point.bpm).reduce(math.max) - low;
    const inset = TdSize.sp5;
    final height = size.height - inset * 2;
    return [
      for (final point in trace)
        Offset(
          size.width /
              2 *
              (1 +
                  point.sampledAt.difference(end).inMilliseconds /
                      reach.inMilliseconds),
          spread == 0
              ? size.height / 2
              : inset + height * (1 - (point.bpm - low) / spread),
        ),
    ];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.width / 2;
    final paint = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final readings = points(size);
    canvas.drawPath(Path()..addPolygon(readings, false), paint);
    final atEnd = readings.reduce(
      (a, b) => (b.dx - mid).abs() < (a.dx - mid).abs() ? b : a,
    );

    final markPaint = Paint()
      ..color = mark
      ..strokeWidth = 1;
    for (var y = 0.0; y < size.height; y += 4) {
      final end = (y + 2).clamp(0.0, size.height);
      canvas.drawLine(Offset(mid, y), Offset(mid, end), markPaint);
    }
    canvas.drawCircle(atEnd, TdSize.sp5, Paint()..color = dot);
    canvas.drawCircle(
      atEnd,
      TdSize.sp5,
      Paint()
        ..color = mark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(WorkoutDropPainter oldDelegate) =>
      oldDelegate.trace != trace ||
      oldDelegate.end != end ||
      oldDelegate.line != line ||
      oldDelegate.mark != mark ||
      oldDelegate.dot != dot;
}

/// One split: its pace over a bar, and its number.
class WorkoutSplitBars extends StatelessWidget {
  const WorkoutSplitBars({
    super.key,
    required this.splits,
    this.zones = const [],
  });

  /// Pace in seconds per kilometre, one per full kilometre.
  final List<int> splits;

  /// The zone of each split, 1 to 5; a missing zone draws no dot.
  final List<int?> zones;

  static const double _minHeight = 18;
  static const double _maxHeight = 54;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    if (splits.isEmpty) return const SizedBox.shrink();
    final slowest = splits.reduce((a, b) => a > b ? a : b);
    final fastest = splits.reduce((a, b) => a < b ? a : b);
    final spread = slowest - fastest;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 100),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var index = 0; index < splits.length; index++)
            SizedBox(
              width: TdSize.sp40,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                spacing: TdSize.sp3,
                children: [
                  Text(
                    WorkoutSummaryCopy.paceText(splits[index]),
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsTiny,
                      fontWeight: TdWeight.fwRegular,
                      color: splits[index] == fastest ? colors.ink : colors.mut,
                      height: 11 / TdSize.fsTiny,
                    ),
                  ),
                  Container(
                    width: TdSize.sp32 - TdSize.sp2,
                    height: spread == 0
                        ? _maxHeight
                        : _minHeight +
                              (slowest - splits[index]) /
                                  spread *
                                  (_maxHeight - _minHeight),
                    decoration: BoxDecoration(
                      color: splits[index] == fastest ? colors.ac : colors.dg,
                      borderRadius: BorderRadius.circular(TdSize.r8),
                    ),
                  ),
                  Text(
                    '${index + 1}',
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsXs,
                      fontWeight: TdWeight.fwRegular,
                      color: colors.mut,
                      height: 13 / TdSize.fsXs,
                    ),
                  ),
                  if (index < zones.length && zones[index] != null)
                    _ZoneDot(zone: zones[index]!)
                  else
                    const SizedBox(height: TdSize.sp6),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The 6 px dot that names a split's heart-rate zone.
class _ZoneDot extends StatelessWidget {
  const _ZoneDot({required this.zone});

  final int zone;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      width: TdSize.sp6,
      height: TdSize.sp6,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: switch (zone) {
          5 => colors.ac,
          4 => colors.dg,
          3 => colors.mut,
          2 => colors.dim,
          _ => colors.dl,
        },
      ),
    );
  }
}

/// The mind workout's heart-rate line over its baseline.
class WorkoutCalmChart extends StatelessWidget {
  const WorkoutCalmChart({super.key, required this.values});

  /// Heart rate inside the session, in reading order.
  final List<int> values;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: TdSize.sp40 * 2 + TdSize.sp12,
      child: CustomPaint(
        painter: _CalmPainter(
          values: values,
          line: context.td.acx,
          baseline: context.td.line,
        ),
      ),
    );
  }
}

class _CalmPainter extends CustomPainter {
  const _CalmPainter({
    required this.values,
    required this.line,
    required this.baseline,
  });

  final List<int> values;
  final Color line;
  final Color baseline;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      Offset(0, size.height * 0.72),
      Offset(size.width, size.height * 0.72),
      Paint()
        ..color = baseline
        ..strokeWidth = 1,
    );
    if (values.length < 2) return;
    final low = values.reduce((a, b) => a < b ? a : b);
    final high = values.reduce((a, b) => a > b ? a : b);
    final spread = high - low;
    final step = size.width / (values.length - 1);
    final path = Path();
    for (var index = 0; index < values.length; index++) {
      final fraction = spread == 0 ? 0.5 : (values[index] - low) / spread;
      final point = Offset(index * step, size.height * (0.9 - fraction * 0.75));
      if (index == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CalmPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.line != line ||
      oldDelegate.baseline != baseline;
}

/// The load track: the workout's load and the usual mark.
class WorkoutLoadTrack extends StatelessWidget {
  const WorkoutLoadTrack({super.key, required this.load, this.usual});

  final double load;
  final double? usual;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final scale = [
      WorkoutSummaryCopy.loadScale,
      load,
      ?usual,
    ].reduce(math.max);
    final filled = (load / scale).clamp(0.0, 1.0);
    final mark = usual == null ? null : (usual! / scale).clamp(0.0, 1.0);
    return SizedBox(
      height: TdSize.sp10,
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.well,
                borderRadius: BorderRadius.circular(TdSize.rPill),
              ),
            ),
          ),
          Positioned.fill(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: filled,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.ac,
                    borderRadius: BorderRadius.circular(TdSize.rPill),
                  ),
                ),
              ),
            ),
          ),
          if (mark != null)
            Align(
              alignment: Alignment(mark * 2 - 1, 0),
              child: SizedBox(
                width: TdSize.sp2,
                height: TdSize.sp10,
                child: ColoredBox(color: colors.ink),
              ),
            ),
        ],
      ),
    );
  }
}

/// The five-step training effect scale.
class WorkoutEffectScale extends StatelessWidget {
  const WorkoutEffectScale({super.key, required this.effect});

  final double effect;

  static const int _segments = 5;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return SizedBox(
      height: TdSize.sp8,
      child: Row(
        spacing: TdSize.sp3,
        children: [
          for (var index = 0; index < _segments; index++)
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(TdSize.rXs),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(color: colors.well),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: (effect - index).clamp(0.0, 1.0),
                        heightFactor: 1,
                        child: ColoredBox(color: colors.ac),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The dashed block OpenPencil draws in place of a card that has nothing to show.
class WorkoutPlaceholder extends StatelessWidget {
  const WorkoutPlaceholder({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 55),
      child: DottedBorder(
        options: RoundedRectDottedBorderOptions(
          radius: const Radius.circular(TdSize.rXl),
          strokeWidth: 1.5,
          color: colors.dl,
          dashPattern: const [3, 3],
          padding: EdgeInsets.zero,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: TdSize.sp14,
            vertical: TdSize.sp12,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: TdSize.sp6,
            children: [
              Row(
                spacing: TdSize.sp6,
                children: [
                  Icon(icon, size: TdSize.sp15, color: colors.dim),
                  Flexible(
                    child: Text(
                      text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: TdFont.fontSans,
                        fontSize: TdSize.fsSm,
                        fontWeight: TdWeight.fwRegular,
                        color: colors.dim,
                        height: 15 / TdSize.fsSm,
                      ),
                    ),
                  ),
                ],
              ),
              Container(
                height: TdSize.sp10,
                decoration: BoxDecoration(
                  color: colors.well,
                  borderRadius: BorderRadius.circular(TdSize.rPill),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
