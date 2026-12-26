// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/utils/sport_display.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/text_width.dart';
import 'package:heliolytics/data/services/workouts/workout_track_math.dart';
import 'package:heliolytics/modules/live_glance/controllers/live_glance_controller.dart';
import 'package:heliolytics/modules/live_glance/views/live_glance_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The live workout as Today's first card.
///
/// It draws the sport and when it started, the heart rate, the elapsed clock,
/// the pace, average heart rate and calories, and the pause or resume and back
/// to workout actions. Without a live workout it
/// draws nothing, and a finished workout the server has not stored draws the
/// retry row in the same slot.
class LiveGlanceHero extends StatelessWidget {
  const LiveGlanceHero({super.key});

  static const double _tileSize = 34;
  static const double _pillHeight = 27;
  static const double _signalHeight = 57;
  static const double _actionHeight = 48;
  static const double _pauseWidth = 108;

  @override
  Widget build(BuildContext context) {
    // A page can be built without the shell, as tests and previews do, and
    // then there is no live workout to show.
    if (!Get.isRegistered<LiveGlanceController>()) {
      return const SizedBox.shrink();
    }
    final controller = Get.find<LiveGlanceController>();
    return Obx(() {
      final state = controller.state;
      if (state == LiveGlanceState.none) {
        return controller.notSaved
            ? _notSavedRow(context, controller)
            : const SizedBox.shrink();
      }
      if (state == LiveGlanceState.stillQuestion) {
        return const SizedBox.shrink();
      }
      return _card(context, controller, state);
    });
  }

  Widget _card(
    BuildContext context,
    LiveGlanceController controller,
    LiveGlanceState state,
  ) {
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp16,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          _head(context, controller),
          _clock(context, controller),
          _signals(context, controller),
          _actions(context, controller, state),
        ],
      ),
    );
  }

  /// The sport tile, its name and when recording started, and the heart rate.
  Widget _head(BuildContext context, LiveGlanceController controller) {
    final td = context.td;
    final sportId = controller.sportId ?? '';
    final startedAt = controller.startedAt;
    final bpm = controller.bpm;
    return Row(
      spacing: TdSize.sp10,
      children: [
        Container(
          width: _tileSize,
          height: _tileSize,
          decoration: BoxDecoration(
            color: td.ac,
            borderRadius: BorderRadius.circular(TdSize.rTile),
          ),
          child: Icon(
            sportIconFor(title: '', sportId: sportId),
            size: 15,
            color: td.onac,
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp1,
            children: [
              Text(
                LiveGlanceCopy.sportName(sportId),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsBodyLg,
                  fontWeight: TdWeight.fwBold,
                  color: td.ink,
                ),
              ),
              if (startedAt != null)
                Text(
                  LiveGlanceCopy.recordingSince(startedAt),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    fontWeight: TdWeight.fwRegular,
                    color: td.mut,
                  ),
                ),
            ],
          ),
        ),
        if (bpm != null)
          Container(
            constraints: const BoxConstraints(minHeight: _pillHeight),
            padding: const EdgeInsets.symmetric(
              horizontal: TdSize.sp10,
              vertical: TdSize.sp6,
            ),
            decoration: BoxDecoration(
              color: td.ac,
              borderRadius: BorderRadius.circular(TdSize.rPill),
            ),
            child: Row(
              spacing: TdSize.sp5,
              children: [
                Icon(TdIcons.heart, size: TdSize.sp14, color: td.onac),
                Text(
                  '$bpm',
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsSm,
                    fontWeight: TdWeight.fwBold,
                    height: 15 / TdSize.fsSm,
                    color: td.onac,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// The big elapsed clock.
  Widget _clock(BuildContext context, LiveGlanceController controller) {
    // A clock past an hour is wider than the card.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        LiveGlanceCopy.clock(controller.elapsedSec),
        maxLines: 1,
        textHeightBehavior: const TextHeightBehavior(
          leadingDistribution: TextLeadingDistribution.even,
        ),
        style: TextStyle(
          fontFamily: TdFont.fontSans,
          fontSize: TdSize.fsHero,
          fontWeight: TdWeight.fwBold,
          letterSpacing: -5,
          height: 0.9,
          color: context.td.ink,
        ),
      ),
    );
  }

  /// Pace, average heart rate and calories, each with the capsule's dash when
  /// the workout has no value.
  Widget _signals(BuildContext context, LiveGlanceController controller) {
    // Enlarged text shrinks to its tile's width, so the tiles would differ in
    // height.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          Expanded(
            child: _Signal(
              label: LiveGlanceCopy.paceLabel,
              value: _clockOrDash(switch (controller.paceSecPerKm) {
                null => null,
                final pace => paceInChosenUnit(pace),
              }),
            ),
          ),
          Expanded(
            child: _Signal(
              label: LiveGlanceCopy.avgHrLabel,
              value: _numberOrDash(controller.avgBpm),
            ),
          ),
          Expanded(
            child: _Signal(
              label: LiveGlanceCopy.kcalLabel,
              value: _numberOrDash(controller.kcal),
            ),
          ),
        ],
      ),
    );
  }

  static String _clockOrDash(int? sec) =>
      sec == null ? LiveGlanceCopy.dash : LiveGlanceCopy.clock(sec);

  static String _numberOrDash(int? value) =>
      value == null ? LiveGlanceCopy.dash : '$value';

  /// Pause, or Resume while paused, and back to run; one above the other when
  /// a label does not fit on its line.
  Widget _actions(
    BuildContext context,
    LiveGlanceController controller,
    LiveGlanceState state,
  ) {
    final paused = state == LiveGlanceState.paused;
    final pauseLabel = paused ? LiveGlanceCopy.resume : LiveGlanceCopy.pause;
    final pause = TdButton(
      label: pauseLabel,
      icon: paused ? TdIcons.play : TdIcons.pause,
      kind: ButtonKind.secondary,
      height: _actionHeight,
      onPressed: paused ? controller.resume : controller.pause,
    );
    final back = TdButton(
      label: LiveGlanceCopy.backToWorkout,
      icon: TdIcons.arrowUpRight,
      height: _actionHeight,
      onPressed: () => _open(controller),
    );
    return LayoutBuilder(
      builder: (context, box) {
        // TdButton's icon and gap, and its padding around enlarged text.
        final taken =
            18 + TdSize.sp8 + (tdLargeText(context) ? TdSize.sp8 * 2 : 0);
        bool fits(String label, double width) =>
            textWidth(context, label, _actionLabel) <= width - taken;
        return fits(pauseLabel, _pauseWidth) &&
                fits(
                  LiveGlanceCopy.backToWorkout,
                  box.maxWidth - _pauseWidth - TdSize.sp8,
                )
            ? Row(
                spacing: TdSize.sp8,
                children: [
                  SizedBox(width: _pauseWidth, child: pause),
                  Expanded(child: back),
                ],
              )
            : Column(spacing: TdSize.sp8, children: [pause, back]);
      },
    );
  }

  static const TextStyle _actionLabel = TextStyle(
    fontFamily: TdFont.fontSans,
    fontSize: TdSize.fsTitleSm,
    fontWeight: TdWeight.fwBold,
  );

  /// The row shown when the finished workout did not reach the server.
  ///
  /// The retry keeps the workout's client id, so the server receives the one
  /// session the phone recorded.
  Widget _notSavedRow(BuildContext context, LiveGlanceController controller) {
    final td = context.td;
    return TdCard(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp14,
        TdSize.sp10,
        TdSize.sp10,
        TdSize.sp8,
      ),
      child: Row(
        spacing: TdSize.sp10,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp1,
              children: [
                Text(
                  LiveGlanceCopy.notSaved,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsLabel,
                    fontWeight: TdWeight.fwBold,
                    color: td.ink,
                  ),
                ),
                Text(
                  controller.retryFailed.value
                      ? LiveGlanceCopy.stillNotSaved
                      : LiveGlanceCopy.notSavedCheck,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsCaption,
                    color: td.mut,
                  ),
                ),
              ],
            ),
          ),
          TdPill(
            label: controller.retrying.value
                ? LiveGlanceCopy.sending
                : LiveGlanceCopy.retry,
            size: PillSize.compact,
            onTap: controller.retrying.value ? null : controller.retry,
          ),
        ],
      ),
    );
  }

  void _open(LiveGlanceController controller) {
    final route = controller.liveRoute;
    final sport = controller.sportId;
    if (route == null || sport == null) return;
    Get.toNamed<void>(route, parameters: {Routes.sportParam: sport});
  }
}

/// One well tile: a muted label over a bold value.
class _Signal extends StatelessWidget {
  const _Signal({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return MergeSemantics(
      child: Container(
        constraints: const BoxConstraints(
          minHeight: LiveGlanceHero._signalHeight,
        ),
        padding: const EdgeInsets.fromLTRB(
          TdSize.sp10,
          TdSize.sp9,
          TdSize.sp10,
          TdSize.sp8,
        ),
        decoration: BoxDecoration(
          color: td.well,
          borderRadius: BorderRadius.circular(TdSize.rTile),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: TdSize.sp2,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwRegular,
                  color: td.mut,
                ),
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsValue,
                  fontWeight: TdWeight.fwBold,
                  color: td.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
