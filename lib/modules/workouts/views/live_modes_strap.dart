// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_pill.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/modules/workouts/controllers/live_modes_controller.dart';
import 'package:heliolytics/modules/workouts/views/live_modes_copy.dart';

const EdgeInsets _cardPadding = EdgeInsets.symmetric(
  horizontal: TdSize.sp20,
  vertical: TdSize.sp14,
);

/// The strap away strip: what is missing and the way to retry it.
class LiveModesStrapStrip extends StatelessWidget {
  const LiveModesStrapStrip({super.key, required this.controller});

  final LiveModesController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp12,
        vertical: TdSize.sp10,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.r22),
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.ac,
              borderRadius: BorderRadius.circular(TdSize.rLg),
            ),
            child: Icon(TdIcons.watch, size: 18, color: colors.onac),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp1,
              children: [
                Text(
                  LiveModesCopy.strapNotConnected,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsLabel,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                    height: 17 / TdSize.fsLabel,
                  ),
                ),
                Text(
                  controller.live.value.errorMessage ??
                      LiveModesCopy.recordingGoesOn,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsXs,
                    fontWeight: TdWeight.fwRegular,
                    color: colors.mut,
                    height: 13 / TdSize.fsXs,
                  ),
                ),
              ],
            ),
          ),
          TdPill(
            label: controller.connecting.value
                ? LiveModesCopy.connecting
                : LiveModesCopy.retry,
            tone: PillTone.ink,
            size: PillSize.compact,
            onTap: controller.connecting.value ? null : controller.retryLive,
          ),
        ],
      ),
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
          Text(
            LiveModesCopy.heartRate,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              color: colors.mut,
              letterSpacing: TdSize.lsCaps,
              height: 14 / TdSize.fsCaption,
            ),
          ),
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
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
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

/// The soft heart card: the strap samples as one accent line.
class LiveModesHeart extends StatelessWidget {
  const LiveModesHeart({super.key, required this.controller});

  final LiveModesController controller;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return TdCard(
      padding: _cardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp12,
        children: [
          Text(
            LiveModesCopy.heartRate,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwMedium,
              color: colors.mut,
              letterSpacing: TdSize.lsCaps,
              height: 14 / TdSize.fsCaption,
            ),
          ),
          Container(
            height: 90,
            padding: const EdgeInsets.all(TdSize.sp8),
            decoration: BoxDecoration(
              color: colors.well,
              borderRadius: BorderRadius.circular(TdSize.rTile),
            ),
            child: CustomPaint(
              painter: _HeartLine(
                samples: controller.recentSamples,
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
  const _HeartLine({required this.samples, required this.color});

  final List<LiveHrSample> samples;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (samples.length < 2) return;
    final low = samples.map((sample) => sample.bpm).reduce(math.min);
    final high = samples.map((sample) => sample.bpm).reduce(math.max);
    final span = math.max(1, high - low);
    final step = size.width / (samples.length - 1);
    final path = Path();
    for (var index = 0; index < samples.length; index++) {
      final x = index * step;
      final y = size.height - (samples[index].bpm - low) / span * size.height;
      if (index == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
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
      oldDelegate.samples != samples || oldDelegate.color != color;
}
