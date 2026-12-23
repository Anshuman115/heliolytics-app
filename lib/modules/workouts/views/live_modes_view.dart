// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:dotted_border/dotted_border.dart';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_pill.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/core/widgets/td_screen.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/modules/workouts/controllers/live_modes_controller.dart';
import 'package:heliolytics/modules/workouts/views/live_modes_copy.dart';
import 'package:heliolytics/modules/workouts/views/live_modes_header.dart';
import 'package:heliolytics/modules/workouts/views/live_modes_hero.dart';
import 'package:heliolytics/modules/workouts/views/live_modes_signals.dart';
import 'package:heliolytics/modules/workouts/views/live_modes_strap.dart';
import 'package:heliolytics/modules/workouts/views/workout_live_controls.dart';
import 'package:heliolytics/modules/workouts/views/workout_stop_sheet.dart';

/// The Live · modes screen: a workout in progress of any sport but distance.
class LiveModesView extends GetView<LiveModesController> {
  const LiveModesView({super.key});

  @override
  Widget build(BuildContext context) =>
      _Ticker(controller: controller, child: Obx(_body));

  Widget _body() {
    final paused = controller.sessionState == WorkoutSessionState.paused;
    // The sheet sits outside TdScreen's Scaffold: the Material gives its text the theme's style instead of the debug underline.
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          TdScreen(
            bottom: WorkoutLiveControls(
              paused: paused,
              onPause: controller.pause,
              onResume: controller.resume,
              onStop: controller.askEnd,
            ),
            child: _page(paused),
          ),
          if (controller.endAsked.value)
            WorkoutStopSheet.end(
              sportName: controller.sport.name,
              elapsedSec: controller.elapsedSec ?? 0,
              paused: paused,
              onEnd: controller.stop,
              onKeepGoing: controller.keepGoing,
            ),
        ],
      ),
    );
  }

  Widget _page(bool paused) {
    final away = controller.state == LiveModesState.strapAway;
    final bpm = controller.liveBpm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        LiveModesHeader(controller: controller, paused: paused),
        if (away) LiveModesStrapStrip(controller: controller),
        LiveModesHero(
          caption: LiveModesCopy.timeCaption,
          chip: away
              ? const _MutedChip()
              : bpm == null
              ? null
              : TdPill(
                  label: LiveModesCopy.zoneChip(bpm, controller.zone),
                  icon: TdIcons.heart,
                  tone: PillTone.well,
                ),
          value: LiveModesCopy.clock(controller.elapsedSec),
          foot: away
              ? LiveModesCopy.heartRatePaused
              : LiveModesCopy.average(controller.averageBpm),
          note: controller.note,
        ),
        if (away)
          const LiveModesHeartWaiting()
        else
          LiveModesHeart(controller: controller),
        LiveModesSignals(controller: controller),
      ],
    );
  }
}

/// Rebuilds the page once a second, so the clock moves.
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
