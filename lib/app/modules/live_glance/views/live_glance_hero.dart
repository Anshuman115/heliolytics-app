// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/modules/live_glance/controllers/live_glance_controller.dart';
import 'package:heliolytics/app/modules/live_glance/views/live_glance_copy.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The live workout as Today's first card.
///
/// It draws the sport and when it started, the heart rate, the elapsed clock,
/// the distance goal with its dots, the pace, average heart rate and calories,
/// and the pause or resume and back to run actions. Without a live workout it
/// draws nothing, and a finished workout the server has not stored draws the
/// retry row in the same slot.
class LiveGlanceHero extends StatelessWidget {
  const LiveGlanceHero({super.key});

  static const double _tileSize = 34;
  static const double _pillHeight = 27;
  static const int _dots = 8;
  static const double _signalHeight = 57;
  static const double _actionHeight = 48;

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
    final td = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp16,
        horizontal: TdSize.sp20,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp8,
        children: [
          _head(context, controller),
          _clock(context, controller),
          if (_goal(context, controller) case final goal?) goal,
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
    final family =
        controller.family ?? sportById(sportId)?.family ?? SportFamily.other;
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
          child: Icon(_sportIcon(family), size: 15, color: td.onac),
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
            height: _pillHeight,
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
    return Align(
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

  /// `KM 4 OF 8` and `3.7 km to go` over one dot per kilometre, or nothing
  /// without a distance goal.
  Widget? _goal(BuildContext context, LiveGlanceController controller) {
    final kmGoal = controller.kmGoal;
    final kmToGoM = controller.kmToGoM;
    final kmDone = controller.kmDone;
    if (kmGoal == null || kmToGoM == null) return null;
    final dots = kmGoal.clamp(0, _dots);
    final td = context.td;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              LiveGlanceCopy.kmOf(kmDone, kmGoal),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsCaption,
                fontWeight: TdWeight.fwMedium,
                letterSpacing: TdSize.lsCaps,
                color: td.mut,
              ),
            ),
            Text(
              LiveGlanceCopy.kmLeft(kmToGoM),
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsLabel,
                fontWeight: TdWeight.fwBold,
                color: td.ink,
              ),
            ),
          ],
        ),
        Row(
          spacing: TdSize.sp8,
          children: [
            for (var index = 0; index < dots; index++)
              TdDot(
                kind: index < kmDone
                    ? DotKind.good
                    : (index == kmDone ? DotKind.pending : DotKind.empty),
              ),
          ],
        ),
      ],
    );
  }

  /// Pace, average heart rate and calories, each with the capsule's dash when
  /// the workout has no value.
  Widget _signals(BuildContext context, LiveGlanceController controller) {
    return Row(
      spacing: TdSize.sp8,
      children: [
        Expanded(
          child: _Signal(
            label: LiveGlanceCopy.paceLabel,
            value: _clockOrDash(controller.paceSecPerKm),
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
    );
  }

  static String _clockOrDash(int? sec) =>
      sec == null ? LiveGlanceCopy.dash : LiveGlanceCopy.clock(sec);

  static String _numberOrDash(int? value) =>
      value == null ? LiveGlanceCopy.dash : '$value';

  /// Pause, or Resume while paused, and back to run.
  Widget _actions(
    BuildContext context,
    LiveGlanceController controller,
    LiveGlanceState state,
  ) {
    final paused = state == LiveGlanceState.paused;
    return Row(
      spacing: TdSize.sp8,
      children: [
        SizedBox(
          width: 120,
          child: TdButton(
            label: paused ? LiveGlanceCopy.resume : LiveGlanceCopy.pause,
            icon: paused ? TdIcons.play : TdIcons.pause,
            kind: ButtonKind.secondary,
            height: _actionHeight,
            onPressed: paused ? controller.resume : controller.pause,
          ),
        ),
        Expanded(
          child: TdButton(
            label: LiveGlanceCopy.backToRun,
            icon: TdIcons.arrowUpRight,
            height: _actionHeight,
            onPressed: () => _open(controller),
          ),
        ),
      ],
    );
  }

  /// The row shown when the finished workout did not reach the server.
  ///
  /// The retry keeps the workout's client id, so the server receives the one
  /// session the phone recorded.
  Widget _notSavedRow(
    BuildContext context,
    LiveGlanceController controller,
  ) {
    final td = context.td;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp14,
        TdSize.sp10,
        TdSize.sp10,
        TdSize.sp8,
      ),
      decoration: BoxDecoration(
        color: td.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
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
                  LiveGlanceCopy.notSavedCheck,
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
            label: LiveGlanceCopy.retry,
            size: PillSize.compact,
            onTap: controller.retry,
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

  static IconData _sportIcon(SportFamily family) => switch (family) {
    SportFamily.distance => TdIcons.footprints,
    SportFamily.indoorCardio => TdIcons.heartPulse,
    SportFamily.strengthIntervals => TdIcons.dumbbell,
    SportFamily.mindBody => TdIcons.flower2,
    SportFamily.games => TdIcons.trophy,
    SportFamily.other => TdIcons.shapes,
  };
}

/// One well tile: a muted label over a bold value.
class _Signal extends StatelessWidget {
  const _Signal({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final td = context.td;
    return Container(
      height: LiveGlanceHero._signalHeight,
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
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsCaption,
              fontWeight: TdWeight.fwRegular,
              color: td.mut,
            ),
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsValue,
              fontWeight: TdWeight.fwBold,
              color: td.ink,
            ),
          ),
        ],
      ),
    );
  }
}
