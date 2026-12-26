import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/modules/workouts/controllers/live_modes_controller.dart';

import '../../../support/haptics_support.dart';
import '../live_distance_test_support.dart';
import '../live_modes_test_support.dart';

Future<LiveModesFixture> _loaded({
  String sportId = 'badminton',
  bool startFails = false,
  int? bpm = 152,
  LiveHrPhase phase = LiveHrPhase.fresh,
  bool batteryFails = false,
  void Function(String clientId)? openSummary,
}) async {
  final harness = LiveModesFixture.create(
    sportId: sportId,
    startFails: startFails,
    bpm: bpm,
    phase: phase,
    batteryFails: batteryFails,
    openSummary: openSummary,
  );
  await harness.controller.load();
  return harness;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => registerFallbackValue(liveFallbackSession()));

  test('an end from the notification opens the summary once', () async {
    final opened = <String>[];
    final harness = await _loaded(openSummary: opened.add);
    harness.controller.onInit();
    addTearDown(harness.controller.onClose);
    await pumpEventQueue();
    final clientId = harness.recorder.clientId!;

    await harness.recorder.stopAtStill();
    await pumpEventQueue();

    expect(opened, [clientId]);
  });

  group('load', () {
    test('starts the workout and reads its values', () async {
      final harness = await _loaded();
      final controller = harness.controller;

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.session?.sportId, 'badminton');
      expect(controller.elapsedSec, 1476);
      expect(controller.steps, 3020);
      expect(controller.kcal, 238);
      expect(controller.averageBpm, 148);
      expect(controller.peakBpm, 176);
      expect(controller.hardMinutes, 9);
      expect(controller.batteryPercent.value, 84);
      expect(controller.zone, 4);
      verify(() => harness.uploader.upsert(any(), any())).called(1);
    });

    test('the time runs with the clock, with no sensor update', () async {
      final harness = await _loaded();

      harness.clock.advance(const Duration(seconds: 5));

      expect(harness.controller.elapsedSec, 1481);
    });

    test('every sport but distance opens on the free frame', () async {
      for (final id in ['badminton', 'football', 'strength', 'hiit', 'yoga']) {
        final harness = await _loaded(sportId: id);
        expect(harness.controller.state, LiveModesState.free, reason: id);
      }
    });

    test('a recording that cannot start leaves the page failed', () async {
      final harness = await _loaded(startFails: true);

      expect(harness.controller.status.value, LoadStatus.failed);
      expect(harness.controller.session, isNull);
      verifyNever(() => harness.uploader.upsert(any(), any()));
    });

    test('reopening the page attaches to the running workout', () async {
      final harness = await _loaded();
      harness.clock.advance(const Duration(seconds: 60));
      await harness.controller.pause();
      final started = harness.recorder.current!;
      final connectivity = MockConnectivityState();
      when(() => connectivity.offline).thenReturn(false.obs);

      final reopened = LiveModesController(
        sport: sportById('badminton')!,
        recorder: harness.recorder,
        liveHr: harness.liveHr,
        band: harness.band,
        connectivity: connectivity,
        now: () => harness.clock.now,
      );
      await reopened.load();

      expect(harness.recorder.clientId, started.clientId);
      expect(reopened.sessionState, WorkoutSessionState.paused);
      expect(reopened.session!.pauses, hasLength(1));
      expect(reopened.status.value, LoadStatus.ready);
    });

    test('a battery failure keeps the page ready', () async {
      final harness = await _loaded(batteryFails: true);

      expect(harness.controller.status.value, LoadStatus.ready);
      expect(harness.controller.batteryPercent.value, isNull);
    });
  });

  group('strap away', () {
    test('a strap that is not streaming shows the strap frame', () async {
      final harness = await _loaded(phase: LiveHrPhase.idle, bpm: null);

      expect(harness.controller.state, LiveModesState.strapAway);
      expect(harness.controller.zone, isNull);
    });

    test('a stale reading shows the strap frame with no zone', () async {
      final harness = await _loaded(phase: LiveHrPhase.stale);

      expect(harness.controller.state, LiveModesState.strapAway);
      expect(harness.controller.readingsStopped, isTrue);
      expect(harness.controller.liveBpm, isNull);
      expect(harness.controller.zone, isNull);
    });

    test('Retry restarts a stale run', () async {
      final harness = await _loaded(phase: LiveHrPhase.stale);
      clearInteractions(harness.liveHr);

      await harness.controller.retryLive();

      verifyInOrder([
        () => harness.liveHr.stopMonitoring(),
        () => harness.liveHr.startMonitoring(),
      ]);
    });
  });

  group('stop', () {
    test('Stop asks first and the workout keeps recording', () async {
      final harness = await _loaded();
      final controller = harness.controller;

      controller.askEnd();
      harness.clock.advance(const Duration(seconds: 10));

      expect(controller.endAsked.value, isTrue);
      expect(controller.sessionState, WorkoutSessionState.recording);
      expect(controller.elapsedSec, 1486);

      controller.keepGoing();

      expect(controller.endAsked.value, isFalse);
      expect(controller.sessionState, WorkoutSessionState.recording);
    });

    test('ending opens the summary while the upload still runs', () async {
      final opened = <String>[];
      final harness = await _loaded(openSummary: opened.add);
      final clientId = harness.recorder.clientId!;
      final upload = Completer<WorkoutSession>();
      when(
        () => harness.uploader.upsert(any(), any()),
      ).thenAnswer((_) => upload.future);

      await harness.controller.stop();

      expect(upload.isCompleted, isFalse);
      expect(harness.controller.sessionState, WorkoutSessionState.finished);
      expect(opened, [clientId]);
    });

    test('a second tap on End opens the summary once', () async {
      final opened = <String>[];
      final harness = await _loaded(openSummary: opened.add);

      await Future.wait([
        harness.controller.stop(),
        harness.controller.stop(),
      ]);

      expect(opened, hasLength(1));
    });

    test('a paused workout can end', () async {
      final harness = await _loaded(openSummary: (_) {});
      await harness.controller.pause();
      await harness.controller.stop();

      expect(harness.controller.sessionState, WorkoutSessionState.finished);
      expect(harness.controller.session!.pauses.single.endedAt, isNotNull);
    });
  });

  group('feedback', () {
    test('pause, resume and end are felt once each', () async {
      final felt = recordHaptics();
      final harness = await _loaded(openSummary: (_) {});
      final controller = harness.controller;
      expect(felt, isEmpty, reason: 'opening the page is silent');

      await controller.pause();
      await controller.pause();
      expect(felt, [actionTick]);

      await controller.resume();
      await controller.resume();
      expect(felt, [actionTick, lightTick]);

      controller.askEnd();
      expect(felt, hasLength(2));
      await Future.wait([controller.stop(), controller.stop()]);
      expect(felt, [actionTick, lightTick, successTick]);
    });

    test('changes made elsewhere are silent', () async {
      final felt = recordHaptics();
      final harness = await _loaded(openSummary: (_) {});
      harness.controller.onInit();
      addTearDown(harness.controller.onClose);
      await pumpEventQueue();

      await harness.recorder.pause();
      await harness.recorder.resume();
      await harness.recorder.stop();
      await pumpEventQueue();

      expect(felt, isEmpty);
    });

    test('a phone that refuses changes no action', () async {
      final felt = recordHaptics(fails: true);
      final opened = <String>[];
      final harness = await _loaded(openSummary: opened.add);

      await harness.controller.pause();
      expect(harness.controller.sessionState, WorkoutSessionState.paused);
      await harness.controller.stop();
      await pumpEventQueue();

      expect(felt, [actionTick, successTick]);
      expect(opened, hasLength(1));
    });

    test('a zone that settles is felt once', () async {
      final felt = recordHaptics();
      final harness = await _loaded();
      harness.controller.onInit();
      addTearDown(harness.controller.onClose);
      await pumpEventQueue();

      void beat(int bpm, int seconds) {
        for (var i = 0; i < seconds; i++) {
          harness.clock.advance(const Duration(seconds: 1));
          harness.live.value = LiveHrState(
            phase: LiveHrPhase.fresh,
            bpm: bpm,
            sampledAt: harness.clock.now,
          );
        }
      }

      beat(152, 3);
      beat(140, 10);
      expect(felt, isEmpty);
      beat(140, 20);
      expect(felt, [lightTick]);
    });
  });

  test('closing the page keeps the strap while the workout runs', () async {
    final harness = await _loaded();
    clearInteractions(harness.liveHr);

    harness.controller.onClose();

    verifyNever(() => harness.liveHr.stopMonitoring());
  });
}
