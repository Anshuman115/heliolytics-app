// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/live_glance/controllers/live_glance_controller.dart';
import 'package:heliolytics/app/modules/live_glance/views/live_glance_copy.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The live workout as a capsule above the tab bar.
///
/// It draws nothing without a live workout, and its own gap to the tab bar,
/// because the bar itself must not shrink while no workout records. While a
/// workout records it shows the sport and clock, the pace, heart rate and
/// kilometres left, and a pause action, and the goal bar fills along the
/// bottom. While paused it shows how long the pause has lasted and a resume
/// action. While the phone asks whether the workout is still going it shows
/// the question with end and keep going.
class LiveGlanceCapsule extends GetView<LiveGlanceController> {
  const LiveGlanceCapsule({super.key, this.gap = TdSize.sp10});

  /// The gap the capsule leaves under itself, matching its page's spacing.
  final double gap;

  static const double _recordingHeight = 62;
  static const double _pausedHeight = 58;
  static const double _stillHeight = 56;
  static const double _notSavedHeight = 58;

  static const double _pulseSize = TdSize.sp20;
  static const double _dotSize = TdSize.sp10;
  static const double _pauseSize = TdSize.sp40;
  static const double _actionHeight = 36;
  static const double _barHeight = TdSize.sp4;

  @override
  Widget build(BuildContext context) {
    // A tab page can be built without the shell, as tests and previews do,
    // and then there is no live workout to show.
    if (!Get.isRegistered<LiveGlanceController>()) {
      return const SizedBox.shrink();
    }
    return Obx(() {
      final state = controller.state;
      if (state == LiveGlanceState.none) {
        return controller.notSaved
            ? _notSavedRow(context)
            : const SizedBox.shrink();
      }
      final td = context.td;
      final height = switch (state) {
        LiveGlanceState.recording => _recordingHeight,
        LiveGlanceState.paused => _pausedHeight,
        _ => _stillHeight,
      };
      return Padding(
        padding: EdgeInsets.only(bottom: gap),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _open,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(TdSize.r22),
            child: ColoredBox(
              color: td.ink,
              child: SizedBox(
                height: height,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _row(context, state),
                    if (state != LiveGlanceState.stillQuestion)
                      _goalBar(context),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _row(BuildContext context, LiveGlanceState state) => switch (state) {
    LiveGlanceState.paused => _pausedRow(context),
    LiveGlanceState.stillQuestion => _stillRow(context),
    _ => _recordingRow(context),
  };

  /// OpenPencil's row padding: top, right, bottom, left.
  EdgeInsets _rowPadding(LiveGlanceState state) => switch (state) {
    LiveGlanceState.stillQuestion => const EdgeInsets.fromLTRB(
      TdSize.sp14,
      TdSize.sp10,
      TdSize.sp10,
      TdSize.sp10,
    ),
    _ => const EdgeInsets.fromLTRB(
      TdSize.sp14,
      TdSize.sp10,
      TdSize.sp10,
      TdSize.sp8,
    ),
  };

  Widget _recordingRow(BuildContext context) {
    final td = context.td;
    final sport = controller.sportId;
    return Padding(
      padding: _rowPadding(LiveGlanceState.recording),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          _Pulse(color: td.ac),
          Expanded(
            child: _Lines(
              title: LiveGlanceCopy.running(sport ?? '', controller.elapsedSec),
              subtitle: LiveGlanceCopy.signals(
                paceSecPerKm: controller.paceSecPerKm,
                bpm: controller.bpm,
                kmToGoM: controller.kmToGoM,
              ),
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: controller.pause,
            child: Container(
              width: _pauseSize,
              height: _pauseSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: td.ac,
                borderRadius: BorderRadius.circular(TdSize.rChip),
              ),
              child: Icon(
                TdIcons.pause,
                size: TdSize.sp18,
                color: td.onac,
                semanticLabel: LiveGlanceCopy.pause,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pausedRow(BuildContext context) {
    final td = context.td;
    final sport = controller.sportId;
    return Padding(
      padding: _rowPadding(LiveGlanceState.paused),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          _Pulse(color: td.dim),
          Expanded(
            child: _Lines(
              title: LiveGlanceCopy.paused(controller.pausedSec),
              subtitle: LiveGlanceCopy.running(
                sport ?? '',
                controller.elapsedSec,
              ),
            ),
          ),
          _CapsuleButton(
            label: LiveGlanceCopy.resume,
            fill: td.ac,
            labelColor: td.onac,
            onTap: controller.resume,
          ),
        ],
      ),
    );
  }

  Widget _stillRow(BuildContext context) {
    final td = context.td;
    return Padding(
      padding: _rowPadding(LiveGlanceState.stillQuestion),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          _Pulse(color: td.ac),
          Expanded(
            child: _Lines(
              title: LiveGlanceCopy.stillGoing,
              subtitle: LiveGlanceCopy.stillSinceAt(controller.stillSince),
            ),
          ),
          _CapsuleButton(
            label: LiveGlanceCopy.end,
            border: td.dim,
            labelColor: td.bg,
            onTap: controller.endAtStill,
          ),
          _CapsuleButton(
            label: LiveGlanceCopy.keepGoing,
            fill: td.ac,
            labelColor: td.onac,
            onTap: controller.keepGoing,
          ),
        ],
      ),
    );
  }

  /// The row shown when the finished workout did not reach the server.
  ///
  /// The retry keeps the workout's client id, so the server receives the one
  /// session the phone recorded.
  Widget _notSavedRow(BuildContext context) {
    final td = context.td;
    return Padding(
      padding: EdgeInsets.only(bottom: gap),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(TdSize.r22),
        child: ColoredBox(
          color: td.ink,
          child: SizedBox(
            height: _notSavedHeight,
            child: Padding(
              padding: _rowPadding(LiveGlanceState.paused),
              child: Row(
                spacing: TdSize.sp10,
                children: [
                  _Pulse(color: td.dim),
                  const Expanded(
                    child: _Lines(
                      title: LiveGlanceCopy.notSaved,
                      subtitle: LiveGlanceCopy.notSavedCheck,
                    ),
                  ),
                  _CapsuleButton(
                    label: LiveGlanceCopy.retry,
                    fill: td.ac,
                    labelColor: td.onac,
                    onTap: controller.retry,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The goal bar along the bottom, drawn only for a workout with a distance
  /// goal.
  Widget _goalBar(BuildContext context) {
    final done = controller.progress;
    if (done == null) return const SizedBox.shrink();
    return SizedBox(
      height: _barHeight,
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: done,
          heightFactor: 1,
          child: ColoredBox(color: context.td.ac),
        ),
      ),
    );
  }

  void _open() {
    final route = controller.liveRoute;
    final sport = controller.sportId;
    if (route == null || sport == null) return;
    Get.toNamed<void>(route, parameters: {Routes.sportParam: sport});
  }
}

/// The pulsing dot: a soft halo with a solid dot inside.
class _Pulse extends StatelessWidget {
  const _Pulse({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: LiveGlanceCapsule._pulseSize,
      height: LiveGlanceCapsule._pulseSize,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: LiveGlanceCapsule._pulseSize,
            height: LiveGlanceCapsule._pulseSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.35),
            ),
          ),
          Container(
            width: LiveGlanceCapsule._dotSize,
            height: LiveGlanceCapsule._dotSize,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
        ],
      ),
    );
  }
}

/// The two text lines in the middle of the capsule.
class _Lines extends StatelessWidget {
  const _Lines({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp1,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsLabel,
            fontWeight: TdWeight.fwBold,
            height: 17 / TdSize.fsLabel,
            color: td.bg,
          ),
        ),
        if (subtitle.isNotEmpty)
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwRegular,
              height: 14 / TdSize.fsCaption,
              color: td.dim,
            ),
          ),
      ],
    );
  }
}

/// The 36 high pill the paused and still rows draw.
///
/// The shared pill sizes are shorter than OpenPencil draws here, so this keeps the
/// height and the 14 px side padding without changing the shared component.
class _CapsuleButton extends StatelessWidget {
  const _CapsuleButton({
    required this.label,
    required this.labelColor,
    required this.onTap,
    this.fill,
    this.border,
  });

  final String label;
  final Color labelColor;
  final VoidCallback onTap;
  final Color? fill;
  final Color? border;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: LiveGlanceCapsule._actionHeight,
        padding: const EdgeInsets.symmetric(horizontal: TdSize.sp14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(TdSize.rPill),
          border: border == null ? null : Border.all(color: border!),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsSm,
            fontWeight: TdWeight.fwBold,
            height: 15 / TdSize.fsSm,
            color: labelColor,
          ),
        ),
      ),
    );
  }
}
