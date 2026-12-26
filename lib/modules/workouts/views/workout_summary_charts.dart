// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:dotted_border/dotted_border.dart';

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_screen.dart';
import 'package:heliolytics/core/widgets/text_width.dart';
import 'package:heliolytics/core/widgets/zone_color.dart';
import 'package:heliolytics/data/models/activity_detail.dart';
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
          ring: context.td.ink,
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
    required this.ring,
  });

  final List<HrPoint> trace;
  final DateTime end;
  final Duration reach;
  final Color line;
  final Color mark;
  final Color dot;

  /// The outline of [dot], which is too light to see on a light card.
  final Color ring;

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
        ..color = ring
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
      oldDelegate.dot != dot ||
      oldDelegate.ring != ring;
}

/// The splits as bars, taller for a faster kilometre: the pace above each, its
/// kilometre and zone dot below. They scroll sideways when they do not fit.
class WorkoutSplitBars extends StatelessWidget {
  const WorkoutSplitBars({
    super.key,
    required this.splits,
    required this.fastestSec,
  });

  /// The splits in kilometre order; never empty.
  final List<ActivitySplit> splits;

  /// The pace drawn in the accent; null when no split stands out.
  final int? fastestSec;

  static const double _minHeight = 18;
  static const double _maxHeight = 54;
  static const double _barWidth = TdSize.sp32 - TdSize.sp2;

  static const TextStyle _pace = TextStyle(
    fontFamily: TdFont.fontSans,
    fontSize: TdSize.fsTiny,
    fontWeight: TdWeight.fwRegular,
    height: 11 / TdSize.fsTiny,
  );

  @override
  Widget build(BuildContext context) {
    var slowest = splits.first.sec;
    var fastest = slowest;
    var column = TdSize.sp40;
    for (final split in splits) {
      slowest = math.max(slowest, split.sec);
      fastest = math.min(fastest, split.sec);
      // Large text can make a pace wider than its bar.
      column = math.max(
        column,
        textWidth(context, WorkoutSummaryCopy.paceText(split.sec), _pace) +
            TdSize.sp4,
      );
    }
    final spread = slowest - fastest;
    final width =
        MediaQuery.sizeOf(context).width -
        TdScreen.screenPadding.horizontal -
        TdSize.sp18 * 2;
    final scrolls = column * splits.length > width;
    if (scrolls) {
      // Widen the columns when the edge would fall between two bars: a cut bar
      // shows that the row goes on.
      final cut = width % column - (column - _barWidth) / 2;
      if (cut < TdSize.sp4 || cut > _barWidth - TdSize.sp4) {
        column = width / ((width / column).round() - 0.5);
      }
    }
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final split in splits)
          SizedBox(
            width: column,
            child: _SplitBar(
              split: split,
              height: spread == 0
                  ? _maxHeight
                  : _minHeight +
                        (slowest - split.sec) /
                            spread *
                            (_maxHeight - _minHeight),
              fastest: split.sec == fastestSec,
            ),
          ),
      ],
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 100),
      child: scrolls
          ? SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: row,
            )
          : row,
    );
  }
}

class _SplitBar extends StatelessWidget {
  const _SplitBar({
    required this.split,
    required this.height,
    required this.fastest,
  });

  final ActivitySplit split;
  final double height;
  final bool fastest;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final zone = split.zone;
    return Semantics(
      container: true,
      label: WorkoutSummaryCopy.splitSpoken(
        km: split.km,
        sec: split.sec,
        zone: zone,
      ),
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: TdSize.sp3,
        children: [
          Text(
            WorkoutSummaryCopy.paceText(split.sec),
            maxLines: 1,
            style: WorkoutSplitBars._pace.copyWith(
              color: fastest ? colors.ink : colors.mut,
            ),
          ),
          Container(
            width: WorkoutSplitBars._barWidth,
            height: height,
            decoration: BoxDecoration(
              color: fastest ? colors.ac : colors.dg,
              borderRadius: BorderRadius.circular(TdSize.r8),
            ),
          ),
          Text(
            '${split.km}',
            maxLines: 1,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsXs,
              fontWeight: TdWeight.fwMedium,
              color: colors.mut,
              height: 13 / TdSize.fsXs,
            ),
          ),
          SizedBox.square(
            dimension: TdSize.sp6,
            child: zone == null
                ? null
                : DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: zoneColor(colors, zone),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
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
