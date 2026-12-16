// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/modules/workouts/views/live_modes_view.dart';

import '../live_distance_test_support.dart';
import '../live_modes_test_support.dart';

/// One Live · modes state: the loaded fixture and the taps that set it up.
class LiveModesScene {
  const LiveModesScene(this.fixture, {this.prepare});

  final LiveModesFixture fixture;
  final Future<void> Function(LiveModesFixture fixture)? prepare;
}

TestClock _clock() => TestClock(DateTime.utc(2026, 12, 11, 2, 24, 2));

List<LiveHrSample> _mindSamples(TestClock clock) => [
  for (final (index, bpm) in [58, 60, 63, 61, 62].indexed)
    LiveHrSample(
      bpm: bpm,
      at: clock.now.subtract(Duration(seconds: (5 - index) * 5)),
    ),
];

const WorkoutSetup _mindPlan = WorkoutSetup(
  mindMode: MindBodyMode.time,
  mindTimeSec: 2700,
  quietStrap: true,
);

/// The ten OpenPencil states of Workouts › Live · modes, in OpenPencil order.
const liveModesStems = [
  '00-run-intervals',
  '01-indoor-cardio',
  '02-strength-rest-timer',
  '03-strength-reps-and-kg',
  '04-hiit-timer',
  '05-mind-and-body-dimmed',
  '06-games-periods',
  '07-strap-away',
  '08-strength-set-clock',
  '09-mind-and-body-lit',
];
Map<String, LiveModesScene> liveModesScenes() => {
  '00-run-intervals': LiveModesScene(
    LiveModesFixture.create(
      sportId: 'run',
      clock: _clock(),
      bpm: 164,
      fixture: recordingFixture(
        elapsedSec: 1476,
        distanceM: 960,
        avgPaceSecPerKm: 228,
      ),
    ),
  ),
  '01-indoor-cardio': LiveModesScene(
    LiveModesFixture.create(
      sportId: 'elliptical',
      clock: _clock(),
      bpm: 142,
      setup: const WorkoutSetup(
        goal: DistanceGoal.zone,
        zoneLow: 3,
        zoneHigh: 3,
        timeSec: 1200,
      ),
      fixture: recordingFixture(elapsedSec: 1084, kcal: 164, avgHr: 136),
    ),
  ),
  '02-strength-rest-timer': LiveModesScene(
    LiveModesFixture.create(
      clock: _clock(),
      bpm: 118,
      fixture: recordingFixture(
        elapsedSec: 1476,
        events: const [
          {
            'type': 'set',
            'n': 1,
            'reps': 10,
            'kg': 60,
            'durationSec': 48,
            'atSec': 48,
          },
          {
            'type': 'set',
            'n': 2,
            'reps': 9,
            'kg': 60,
            'durationSec': 52,
            'atSec': 1458,
          },
        ],
        peakHrByRound: const [
          {'round': 1, 'bpm': 162},
          {'round': 2, 'bpm': 156},
        ],
      ),
    ),
  ),
  '03-strength-reps-and-kg': LiveModesScene(
    LiveModesFixture.create(
      clock: _clock(),
      bpm: 118,
      fixture: recordingFixture(
        elapsedSec: 1476,
        events: const [
          {
            'type': 'set',
            'n': 1,
            'reps': 10,
            'kg': 60,
            'durationSec': 48,
            'atSec': 48,
          },
          {
            'type': 'set',
            'n': 2,
            'reps': 9,
            'kg': 60,
            'durationSec': 52,
            'atSec': 1458,
          },
        ],
        peakHrByRound: const [
          {'round': 1, 'bpm': 162},
          {'round': 2, 'bpm': 156},
        ],
      ),
    ),
    prepare: (fixture) async => fixture.controller.openLog(),
  ),
  '04-hiit-timer': LiveModesScene(
    LiveModesFixture.create(
      sportId: 'hiit',
      clock: _clock(),
      bpm: 171,
      fixture: recordingFixture(
        elapsedSec: 126,
        peakHrByRound: const [
          {'round': 1, 'bpm': 162},
          {'round': 2, 'bpm': 168},
          {'round': 3, 'bpm': 172},
          {'round': 4, 'bpm': 176},
          {'round': 5, 'bpm': 171},
        ],
      ),
    ),
  ),
  '05-mind-and-body-dimmed': LiveModesScene(
    LiveModesFixture.create(
      sportId: 'yoga',
      clock: _clock(),
      bpm: 62,
      setup: _mindPlan,
      fixture: recordingFixture(elapsedSec: 1104),
      samples: _mindSamples(_clock()),
    ),
    prepare: (fixture) async => fixture.controller.dim(),
  ),
  '06-games-periods': LiveModesScene(
    LiveModesFixture.create(
      sportId: 'football',
      clock: _clock(),
      bpm: 158,
      fixture: recordingFixture(elapsedSec: 1930, kcal: 412),
    ),
  ),
  '07-strap-away': LiveModesScene(
    LiveModesFixture.create(
      sportId: 'elliptical',
      clock: _clock(),
      bpm: null,
      phase: LiveHrPhase.idle,
      fixture: recordingFixture(elapsedSec: 1084, steps: 2140),
    ),
  ),
  '08-strength-set-clock': LiveModesScene(
    LiveModesFixture.create(
      clock: _clock(),
      bpm: 148,
      fixture: recordingFixture(
        elapsedSec: 1476,
        events: const [
          {
            'type': 'set',
            'n': 1,
            'reps': 10,
            'kg': 60,
            'durationSec': 48,
            'atSec': 48,
          },
          {
            'type': 'set',
            'n': 2,
            'reps': 9,
            'kg': 60,
            'durationSec': 52,
            'atSec': 1344,
          },
        ],
      ),
    ),
  ),
  '09-mind-and-body-lit': LiveModesScene(
    LiveModesFixture.create(
      sportId: 'yoga',
      clock: _clock(),
      bpm: 62,
      setup: _mindPlan,
      fixture: recordingFixture(elapsedSec: 1104),
      samples: _mindSamples(_clock()),
    ),
  ),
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
    await widget.scene.prepare?.call(fixture);
    if (mounted) {
      setState(() => _ready = true);
    }
  }

  @override
  void dispose() {
    widget.scene.fixture.controller.onClose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _ready ? const LiveModesView() : const SizedBox.shrink();
}
