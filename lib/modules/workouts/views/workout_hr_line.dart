// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/chart_bounds.dart';
import 'package:heliolytics/data/models/hr_sample.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_copy.dart';

/// The lowest and highest of [values], or null when there are none.
(int, int)? bpmRange(Iterable<int> values) {
  (int, int)? range;
  for (final value in values) {
    range = switch (range) {
      null => (value, value),
      (final low, final high) => (
        value < low ? value : low,
        value > high ? value : high,
      ),
    };
  }
  return range;
}

/// The runs of [samples] a line may join: broken at each of [pauses] and
/// where two readings are further apart than [maxGap].
List<(int, int)> heartRateRuns(
  List<HeartRateSample> samples, {
  required Duration maxGap,
  List<WorkoutPause> pauses = const [],
}) {
  final runs = <(int, int)>[];
  var first = 0;
  void close(int end) {
    if (end == first) return;
    final from = first;
    final origin = samples[from].sampledAt;
    for (final (start, last) in chartRuns(
      end - from,
      x: (index) => samples[from + index].sampledAt
          .difference(origin)
          .inMilliseconds
          .toDouble(),
      maxStep: maxGap.inMilliseconds.toDouble(),
    )) {
      runs.add((from + start, from + last));
    }
    first = end;
  }

  final edges = [
    for (final pause in pauses) ...[pause.startedAt, ?pause.endedAt],
  ];
  var edge = 0;
  for (var index = 0; index < samples.length; index++) {
    var crossed = false;
    while (edge < edges.length &&
        !edges[edge].isAfter(samples[index].sampledAt)) {
      crossed = true;
      edge++;
    }
    if (crossed) close(index);
  }
  close(samples.length);
  return runs;
}

/// A workout's heart rate over its real time, from [start] to [end], with
/// pauses and missing readings left blank.
class WorkoutHrLine extends StatelessWidget {
  const WorkoutHrLine({
    super.key,
    required this.samples,
    required this.start,
    required this.end,
    required this.maxGap,
    this.pauses = const [],
    this.low,
    this.high,
  });

  /// The readings, oldest first; never empty.
  final List<HeartRateSample> samples;
  final DateTime start;
  final DateTime end;

  /// The longest step between two readings the line still joins.
  final Duration maxGap;
  final List<WorkoutPause> pauses;

  /// The workout's lowest and highest heart rate, which can lie outside
  /// [samples]; the plot keeps room for them.
  final int? low;
  final int? high;

  static const double height = TdSize.sp40 * 2 + TdSize.sp12;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final (lowest, highest) = bpmRange(samples.map((sample) => sample.bpm))!;
    final runs = heartRateRuns(samples, maxGap: maxGap, pauses: pauses);
    return Semantics(
      container: true,
      label: WorkoutSummaryCopy.heartRateSpoken(
        low: lowest,
        high: highest,
        start: start,
        end: end,
        gaps: runs.length - 1,
      ),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: colors.line)),
        ),
        child: CustomPaint(
          size: Size.infinite,
          painter: WorkoutHrPainter(
            samples: samples,
            runs: runs,
            start: start,
            end: end,
            bounds: chartLineBounds([
              lowest.toDouble(),
              highest.toDouble(),
              ?low?.toDouble(),
              ?high?.toDouble(),
            ]),
            color: colors.acx,
          ),
        ),
      ),
    );
  }
}

class WorkoutHrPainter extends CustomPainter {
  const WorkoutHrPainter({
    required this.samples,
    required this.runs,
    required this.start,
    required this.end,
    required this.bounds,
    required this.color,
  });

  final List<HeartRateSample> samples;

  /// The first and last index of each joined stretch.
  final List<(int, int)> runs;
  final DateTime start;
  final DateTime end;
  final (double, double) bounds;
  final Color color;

  static const double _width = TdSize.sp2;

  /// Where the reading at [index] sits on a canvas of [size].
  Offset point(int index, Size size) {
    final span = end.difference(start).inMilliseconds;
    final at = samples[index].sampledAt.difference(start).inMilliseconds;
    final (minY, maxY) = bounds;
    return Offset(
      span <= 0 ? size.width / 2 : size.width * (at / span).clamp(0.0, 1.0),
      size.height * (1 - (samples[index].bpm - minY) / (maxY - minY)),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    final dot = Paint()..color = color;
    for (final (first, last) in runs) {
      final from = point(first, size);
      if (first == last) {
        canvas.drawCircle(from, _width, dot);
        continue;
      }
      path.moveTo(from.dx, from.dy);
      for (var index = first + 1; index <= last; index++) {
        final to = point(index, size);
        path.lineTo(to.dx, to.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = _width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(WorkoutHrPainter oldDelegate) =>
      oldDelegate.samples != samples ||
      oldDelegate.runs != runs ||
      oldDelegate.start != start ||
      oldDelegate.end != end ||
      oldDelegate.bounds != bounds ||
      oldDelegate.color != color;
}
