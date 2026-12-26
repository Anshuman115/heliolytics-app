// ignore_for_file: deprecated_member_use

import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/chart_bounds.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/modules/workouts/controllers/live_modes_controller.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_copy.dart';
import 'package:heliolytics/modules/workouts/views/live_modes_copy.dart';
import 'package:heliolytics/modules/workouts/views/workout_ends_row.dart';
import 'package:heliolytics/modules/workouts/views/workout_hr_line.dart';

const EdgeInsets _cardPadding = EdgeInsets.symmetric(
  horizontal: TdSize.sp20,
  vertical: TdSize.sp14,
);

class _HeartCaption extends StatelessWidget {
  const _HeartCaption();

  @override
  Widget build(BuildContext context) => Text(
    LiveModesCopy.heartRate,
    style: TextStyle(
      fontFamily: TdFont.fontSans,
      fontSize: TdSize.fsCaption,
      fontWeight: TdWeight.fwMedium,
      color: context.td.mut,
      letterSpacing: TdSize.lsCaps,
      height: 14 / TdSize.fsCaption,
    ),
  );
}

/// The strip while no heart rate comes in: whether the strap is away or only
/// its readings stopped, and the way to retry it.
class LiveModesStrapStrip extends StatelessWidget {
  const LiveModesStrapStrip({
    super.key,
    required this.controller,
    required this.paused,
  });

  final LiveModesController controller;
  final bool paused;

  @override
  Widget build(BuildContext context) {
    final stopped = controller.readingsStopped;
    final connecting = controller.connecting.value;
    return TdBanner(
      icon: stopped ? TdIcons.heart : TdIcons.watch,
      title: stopped
          ? LiveDistanceCopy.noHeartRate
          : LiveModesCopy.strapNotConnected,
      subtitle: stopped
          ? LiveModesCopy.noReadings
          : controller.live.value.errorMessage ??
                (paused
                    ? LiveModesCopy.workoutPaused
                    : LiveModesCopy.recordingGoesOn),
      actionLabel: connecting ? LiveModesCopy.connecting : LiveModesCopy.retry,
      onAction: connecting ? null : controller.retryLive,
      size: TdBannerSize.compact,
      radius: TdSize.r22,
    );
  }
}

/// The heart rate card while the strap is away: the placeholder and the note
/// that the missing minutes come back from the strap.
class LiveModesHeartWaiting extends StatelessWidget {
  const LiveModesHeartWaiting({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdCard(
      padding: _cardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          const _HeartCaption(),
          DottedBorder(
            options: RoundedRectDottedBorderOptions(
              radius: const Radius.circular(TdSize.rTile),
              dashPattern: const [3.0833, 3.0833],
              strokeWidth: 1,
              color: colors.dim,
              padding: EdgeInsets.zero,
            ),
            child: const SizedBox(height: 42, width: double.infinity),
          ),
          Row(
            spacing: TdSize.sp6,
            children: [
              Icon(TdIcons.refreshCw, size: 16, color: colors.acx),
              Flexible(
                child: Text(
                  LiveModesCopy.missedMinutes,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsLabel,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 17 / TdSize.fsLabel,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The heart card: the newest strap readings as one accent line, with the
/// lowest and highest of them.
class LiveModesHeart extends StatelessWidget {
  const LiveModesHeart({super.key, required this.controller});

  final LiveModesController controller;

  /// The least heart rate span the line fills the card with, so a steady
  /// heart does not look like a jumpy one.
  static const double _minSpanBpm = 10;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final samples = controller.recentSamples;
    final range = bpmRange(samples.map((sample) => sample.bpm));
    return TdCard(
      padding: _cardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          WorkoutEndsRow(
            start: const _HeartCaption(),
            end: range == null
                ? null
                : Text(
                    LiveModesCopy.minMax(range.$1, range.$2),
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsXs,
                      fontWeight: TdWeight.fwRegular,
                      fontFeatures: tdTabularFigures,
                      color: colors.mut,
                      height: 13 / TdSize.fsXs,
                    ),
                  ),
          ),
          Container(
            height: 90,
            padding: const EdgeInsets.all(TdSize.sp8),
            decoration: BoxDecoration(
              color: colors.well,
              borderRadius: BorderRadius.circular(TdSize.rTile),
            ),
            child: range == null
                ? null
                : CustomPaint(
                    painter: _HeartLine(
                      samples: samples,
                      bounds: chartLineBounds([
                        range.$1.toDouble(),
                        range.$2.toDouble(),
                      ], minSpan: _minSpanBpm),
                      color: colors.acx,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _HeartLine extends CustomPainter {
  const _HeartLine({
    required this.samples,
    required this.bounds,
    required this.color,
  });

  /// The readings, oldest first; never empty.
  final List<LiveHrSample> samples;
  final (double, double) bounds;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final (minY, maxY) = bounds;
    double y(int bpm) => size.height * (1 - (bpm - minY) / (maxY - minY));
    if (samples.length == 1) {
      canvas.drawCircle(
        Offset(size.width / 2, y(samples.first.bpm)),
        3,
        Paint()..color = color,
      );
      return;
    }
    final step = size.width / (samples.length - 1);
    final path = Path();
    for (var index = 0; index < samples.length; index++) {
      final x = index * step;
      if (index == 0) {
        path.moveTo(x, y(samples[index].bpm));
      } else {
        path.lineTo(x, y(samples[index].bpm));
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_HeartLine oldDelegate) =>
      oldDelegate.samples != samples ||
      oldDelegate.bounds != bounds ||
      oldDelegate.color != color;
}
