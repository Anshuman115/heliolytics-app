// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:dotted_border/dotted_border.dart';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_button.dart';
import 'package:heliolytics/app/core/widgets/components/td_pill.dart';
import 'package:heliolytics/app/core/widgets/td_screen.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/modules/workouts/controllers/live_modes_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/live_modes_controls.dart';
import 'package:heliolytics/app/modules/workouts/views/live_modes_copy.dart';
import 'package:heliolytics/app/modules/workouts/views/live_modes_dim.dart';
import 'package:heliolytics/app/modules/workouts/views/live_modes_header.dart';
import 'package:heliolytics/app/modules/workouts/views/live_modes_hero.dart';
import 'package:heliolytics/app/modules/workouts/views/live_modes_log_sheet.dart';
import 'package:heliolytics/app/modules/workouts/views/live_modes_sections.dart';
import 'package:heliolytics/app/modules/workouts/views/live_modes_signals.dart';
import 'package:heliolytics/app/modules/workouts/views/live_modes_strap.dart';

/// The Live · modes screen: a workout in progress of any mode but distance.
class LiveModesView extends GetView<LiveModesController> {
  const LiveModesView({super.key});

  @override
  Widget build(BuildContext context) {
    return _Ticker(controller: controller, child: _body(context));
  }

  Widget _body(BuildContext context) {
    final colors = context.td;
    return Obx(() {
      final state = controller.state;
      if (state == LiveModesState.mindBodyDimmed) {
        return TdScreen(
          padding: EdgeInsets.zero,
          child: LiveModesDim(controller: controller),
        );
      }
      final paused = controller.sessionState == WorkoutSessionState.paused;
      final frame = state == LiveModesState.strengthLog
          ? (controller.restLeftSec > 0
                ? LiveModesState.strengthRest
                : LiveModesState.strengthSet)
          : state;
      final page = _page(context, frame, paused);
      if (state == LiveModesState.strengthLog) {
        return TdScreen(
          padding: EdgeInsets.zero,
          child: Stack(
            children: [
              Padding(padding: TdScreen.screenPadding, child: page),
              Positioned.fill(
                child: ColoredBox(color: colors.ink.withValues(alpha: 0.45)),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: LiveModesLogSheet(controller: controller),
              ),
            ],
          ),
        );
      }
      return TdScreen(child: page);
    });
  }

  Widget _page(BuildContext context, LiveModesState frame, bool paused) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        LiveModesHeader(controller: controller, paused: paused),
        if (frame == LiveModesState.strapAway)
          LiveModesStrapStrip(controller: controller),
        _hero(frame),
        ..._cards(frame),
        LiveModesSignals(controller: controller),
        if (frame == LiveModesState.games)
          _label(context, TdIcons.backpack, LiveModesCopy.phoneCanStay),
        if (frame == LiveModesState.mindBody)
          _label(context, TdIcons.moon, LiveModesCopy.screenDims),
        const Spacer(),
        LiveModesControls(controller: controller),
      ],
    );
  }

  Widget _hero(LiveModesState frame) {
    final note = controller.note;
    return switch (frame) {
      LiveModesState.runIntervals => LiveModesHero(
        caption: LiveModesCopy.repCaption(controller.currentRep),
        chip: _ZoneChip(
          label: LiveModesCopy.zoneChip(controller.bpm, controller.zone),
          accent: true,
        ),
        value: LiveModesCopy.metres(controller.repDistanceLeftM),
        unit: LiveModesCopy.metresUnit,
        foot: LiveModesCopy.repPace(
          controller.repPaceSecPerKm,
          controller.repDistanceM,
        ),
        note: note,
      ),
      LiveModesState.indoorCardio => LiveModesHero(
        caption: LiveModesCopy.heartRate,
        chip: _ZoneChip(
          label: LiveModesCopy.targetZoneShort(
            controller.targetZoneLow,
            controller.targetZoneHigh,
          ),
          accent: true,
        ),
        value: LiveModesCopy.count(controller.bpm),
        unit: LiveModesCopy.bpm,
        foot: LiveModesCopy.zoneTarget(
          controller.targetZoneLow,
          controller.targetZoneHigh,
        ),
        note: note,
      ),
      LiveModesState.strengthRest => LiveModesHero(
        caption: LiveModesCopy.restLeft,
        chip: _ZoneChip(
          label: LiveModesCopy.heartDrop(
            controller.bpm,
            controller.downFromPeakBpm,
          ),
          accent: false,
        ),
        value: LiveModesCopy.clock(controller.restLeftSec),
        foot: LiveModesCopy.nextSet(
          controller.currentSet,
          controller.setsTotal ?? 0,
        ),
        note: note,
      ),
      LiveModesState.strengthSet => LiveModesHero(
        caption: LiveModesCopy.setCaption(
          controller.currentSet,
          controller.setsTotal ?? 0,
        ),
        chip: _ZoneChip(
          label: LiveModesCopy.zoneChip(controller.bpm, controller.zone),
          accent: false,
        ),
        value: LiveModesCopy.clock(controller.setElapsedSec),
        foot: LiveModesCopy.restAfterText(controller.setRestSec),
        note: note,
      ),
      LiveModesState.hiit => _hiitHero(note),
      LiveModesState.games => LiveModesHero(
        caption: LiveModesCopy.periodName(
          controller.currentPeriod,
          controller.periodSplit,
          controller.periodCount,
        ),
        chip: _ZoneChip(
          label: LiveModesCopy.zoneChip(controller.bpm, controller.zone),
          accent: false,
        ),
        value: LiveModesCopy.clock(controller.elapsedSec),
        foot: LiveModesCopy.periodLeft(
          LiveModesCopy.clock(controller.periodLeftSec),
          controller.periodSplit,
        ),
        note: note,
      ),
      LiveModesState.mindBody => LiveModesHero(
        caption: LiveModesCopy.timeOfMinutes(controller.mindTargetMinutes),
        value: LiveModesCopy.clock(controller.elapsedSec),
        foot: LiveModesCopy.bpmDown(
          controller.bpm,
          controller.bpmDownFromStart,
        ).toUpperCase(),
        note: note,
      ),
      LiveModesState.strapAway => LiveModesHero(
        caption: LiveModesCopy.timeCaption,
        chip: const _MutedChip(),
        value: LiveModesCopy.clock(controller.elapsedSec),
        foot: LiveModesCopy.heartRatePaused,
        note: note,
      ),
      LiveModesState.mindBodyDimmed ||
      LiveModesState.strengthLog => const SizedBox.shrink(),
    };
  }

  Widget _hiitHero(String? note) {
    final resting = controller.hiitRestLeftSec > 0;
    return LiveModesHero(
      caption: resting ? LiveModesCopy.restSeconds : LiveModesCopy.workSeconds,
      chip: _ZoneChip(
        label: LiveModesCopy.zoneChip(controller.bpm, controller.zone),
        accent: !resting,
      ),
      value: LiveModesCopy.count(
        resting ? controller.hiitRestLeftSec : controller.hiitWorkLeftSec,
      ),
      unit: LiveModesCopy.seconds,
      foot: resting
          ? LiveModesCopy.thenWork(controller.hiitWorkSec)
          : LiveModesCopy.thenRestText(controller.hiitRestSec),
      note: note,
    );
  }

  List<Widget> _cards(LiveModesState frame) => switch (frame) {
    LiveModesState.runIntervals => [
      LiveModesRepProgress(controller: controller),
    ],
    LiveModesState.indoorCardio => [
      LiveModesZoneProgress(controller: controller),
    ],
    LiveModesState.strengthRest => [
      LiveModesSetRows(controller: controller),
      LiveModesRestActions(controller: controller),
    ],
    LiveModesState.strengthSet => [
      LiveModesSetProgress(controller: controller),
      TdButton(
        label: LiveModesCopy.setDone,
        icon: TdIcons.check,
        onPressed: controller.openLog,
      ),
    ],
    LiveModesState.hiit => [
      LiveModesRoundProgress(controller: controller),
      LiveModesPeaks(controller: controller),
    ],
    LiveModesState.games => [
      LiveModesEffort(controller: controller),
      LiveModesPeriods(controller: controller),
    ],
    LiveModesState.mindBody => [LiveModesHeart(controller: controller)],
    LiveModesState.strapAway => [const LiveModesHeartWaiting()],
    LiveModesState.mindBodyDimmed ||
    LiveModesState.strengthLog => const <Widget>[],
  };

  Widget _label(BuildContext context, IconData icon, String text) {
    return Row(
      spacing: TdSize.sp6,
      children: [
        Icon(icon, size: 16, color: context.td.acx),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              fontWeight: TdWeight.fwRegular,
              color: context.td.mut,
              height: 17 / TdSize.fsLabel,
            ),
          ),
        ),
      ],
    );
  }
}

/// Rebuilds the page once a second, so the countdowns move.
class _Ticker extends StatefulWidget {
  const _Ticker({required this.controller, required this.child});

  final LiveModesController controller;
  final Widget child;

  @override
  State<_Ticker> createState() => _TickerState();
}

class _TickerState extends State<_Ticker> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(
      LiveModesController.tickInterval,
      (_) => widget.controller.tick.value++,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The heart-rate chip in the hero corner.
class _ZoneChip extends StatelessWidget {
  const _ZoneChip({required this.label, required this.accent});

  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return TdPill(
      label: label,
      icon: TdIcons.heart,
      tone: accent ? PillTone.accent : PillTone.well,
    );
  }
}

/// The strap away chip: no reading, drawn in the dim colour.
class _MutedChip extends StatelessWidget {
  const _MutedChip();

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return DottedBorder(
      options: RoundedRectDottedBorderOptions(
        radius: const Radius.circular(TdSize.rPill),
        dashPattern: const [3.0833, 3.0833],
        strokeWidth: 1,
        color: colors.dim,
        padding: EdgeInsets.zero,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: TdSize.sp10,
          vertical: TdSize.sp6,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: TdSize.sp5,
          children: [
            Icon(TdIcons.heart, size: 14, color: colors.dim),
            Text(
              '${LiveModesCopy.empty} ${LiveModesCopy.bpm}',
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsSm,
                fontWeight: TdWeight.fwBold,
                color: colors.dim,
                height: 15 / TdSize.fsSm,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
