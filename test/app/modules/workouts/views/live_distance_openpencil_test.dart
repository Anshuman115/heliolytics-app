// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/modules/workouts/views/live_distance_view.dart';

import '../../../core/support/screen_harness.dart';
import '../live_distance_test_support.dart';

/// 07:54 IST, so the still time the fixtures compute reads 07:46.
TestClock _clock() => TestClock(DateTime.utc(2026, 12, 11, 2, 24, 2));

/// Loads the fixture's controller, runs the frame's action, then draws the
/// screen. The harness pumps and settles, so the async load resolves.
class _LiveScene extends StatefulWidget {
  const _LiveScene(this.fixture, {this.setup});

  final LiveDistanceFixture fixture;
  final Future<void> Function(LiveDistanceFixture fixture)? setup;

  @override
  State<_LiveScene> createState() => _LiveSceneState();
}

class _LiveSceneState extends State<_LiveScene> {
  var _ready = false;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    widget.fixture.put();
    await widget.fixture.controller.load();
    final setup = widget.setup;
    if (setup != null) {
      await setup(widget.fixture);
    }
    if (mounted) {
      setState(() => _ready = true);
    }
  }

  @override
  Widget build(BuildContext context) =>
      _ready ? const LiveDistanceView() : const SizedBox.shrink();
}

void main() {
  setUpAll(() => registerFallbackValue(liveFallbackSession()));

  screenCaptureTests('workouts/live-distance', {
    '00-recording': () =>
        _LiveScene(LiveDistanceFixture.create(clock: _clock())),
    '01-paused': () => _LiveScene(
      LiveDistanceFixture.create(clock: _clock()),
      setup: (fixture) async {
        fixture.clock.advance(const Duration(seconds: 60));
        await fixture.controller.pause();
        fixture.live.value = LiveHrState(
          phase: LiveHrPhase.fresh,
          bpm: 118,
          sampledAt: fixture.clock.now,
        );
        fixture.clock.advance(const Duration(seconds: 84));
      },
    ),
    '02-lap-marked': () => _LiveScene(
      LiveDistanceFixture.create(
        clock: _clock(),
        fixture: recordingFixture(elapsedSec: 1416, lapSecs: const [482, 471]),
      ),
      setup: (fixture) async {
        await fixture.controller.lap();
      },
    ),
    '03-hold-to-stop': () => _LiveScene(
      LiveDistanceFixture.create(clock: _clock()),
      setup: (fixture) async {
        await fixture.controller.beginHold();
        fixture.controller.holdProgress.value = 0.6;
      },
    ),
    '04-gps-weak': () => _LiveScene(
      LiveDistanceFixture.create(
        clock: _clock(),
        fixture: recordingFixture(accuracyM: 48),
      ),
    ),
    '05-looks-like-you-stopped': () =>
        _LiveScene(LiveDistanceFixture.create(clock: _clock(), bpm: 96)),
    '06-map-view': () => _LiveScene(
      LiveDistanceFixture.create(clock: _clock()),
      setup: (fixture) async {
        fixture.controller.toggleMap();
      },
    ),
    '07-finding-gps': () => _LiveScene(
      LiveDistanceFixture.create(
        clock: _clock(),
        fixture: recordingFixture(finding: true),
        bpm: 141,
      ),
    ),
    '08-offline': () =>
        _LiveScene(LiveDistanceFixture.create(clock: _clock(), offline: true)),
    '09-not-saved': () => _LiveScene(
      LiveDistanceFixture.create(clock: _clock(), uploadFails: true),
    ),
    '10-location-off': () => _LiveScene(
      LiveDistanceFixture.create(clock: _clock(), locationAllowed: false),
    ),
  });
}
