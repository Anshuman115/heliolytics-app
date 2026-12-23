// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/modules/workouts/views/live_modes_view.dart';

import '../live_distance_test_support.dart';
import '../live_modes_test_support.dart';

/// One Live · modes state: the loaded fixture and the taps that set it up.
class LiveModesScene {
  const LiveModesScene(this.fixture, {this.prepare});

  final LiveModesFixture fixture;
  final void Function(LiveModesFixture fixture)? prepare;
}

TestClock _clock() => TestClock(DateTime.utc(2026, 12, 11, 2, 24, 2));

LiveModesFixture _badminton() {
  final clock = _clock();
  return LiveModesFixture.create(
    clock: clock,
    bpm: 147,
    fixture: recordingFixture(elapsedSec: 1930, kcal: 412),
    samples: [
      for (final (index, bpm) in [138, 142, 151, 149, 147].indexed)
        LiveHrSample(
          bpm: bpm,
          at: clock.now.subtract(Duration(seconds: (5 - index) * 5)),
        ),
    ],
  );
}

/// The OpenPencil states of Workouts › Live · modes the app still draws.
const liveModesStems = ['07-strap-away', '10-free', '11-end-workout'];

LiveModesScene liveModesScene(String stem) => switch (stem) {
  '07-strap-away' => LiveModesScene(
    LiveModesFixture.create(
      sportId: 'elliptical',
      clock: _clock(),
      bpm: null,
      phase: LiveHrPhase.idle,
      fixture: recordingFixture(elapsedSec: 1084, steps: 2140),
    ),
  ),
  '10-free' => LiveModesScene(_badminton()),
  '11-end-workout' => LiveModesScene(
    _badminton(),
    prepare: (fixture) => fixture.controller.askEnd(),
  ),
  _ => throw ArgumentError.value(stem, 'stem'),
};

/// Loads a scene's fixture, runs its taps, then draws the screen.
class LiveModesSceneView extends StatefulWidget {
  const LiveModesSceneView(this.scene, {super.key});

  final LiveModesScene scene;

  @override
  State<LiveModesSceneView> createState() => _LiveModesSceneViewState();
}

class _LiveModesSceneViewState extends State<LiveModesSceneView> {
  var _ready = false;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    final fixture = widget.scene.fixture;
    fixture.put();
    await fixture.controller.load();
    widget.scene.prepare?.call(fixture);
    if (mounted) setState(() => _ready = true);
  }

  @override
  Widget build(BuildContext context) =>
      _ready ? const LiveModesView() : const SizedBox.shrink();
}
