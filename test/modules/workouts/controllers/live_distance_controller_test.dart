import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/models/workout_setup.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/modules/workouts/controllers/live_distance_controller.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_copy.dart';

import '../../../support/haptics_support.dart';
import '../live_distance_test_support.dart';

WorkoutSession _fallbackSession() => WorkoutSession(
  sportId: 'run',
  state: WorkoutSessionState.recording,
  startedAt: DateTime.utc(2026, 1, 1),
);

ApiException _uploadFailure() =>
    const ApiException(type: ApiFailureType.serverError, path: '/api/workouts');

Future<LiveDistanceFixture> _loaded({
  WorkoutSeed? fixture,
  bool startFails = false,
  int bpm = 152,
  bool offline = false,
  bool locationAllowed = true,
  WorkoutSetup? setup,
  Future<bool> Function()? requestLocationPermission,
  void Function(String clientId)? openSummary,
}) async {
  final harness = LiveDistanceFixture.create(
    fixture: fixture,
    startFails: startFails,
    bpm: bpm,
    offline: offline,
    locationAllowed: locationAllowed,
    setup: setup,
    requestLocationPermission: requestLocationPermission,
    openSummary: openSummary,
  );
  await harness.controller.load();
  return harness;
}

/// The open page: the controller follows the strap and the recorder.
Future<LiveDistanceFixture> _open({int bpm = 152}) async {
  final harness = LiveDistanceFixture.create(bpm: bpm);
  harness.controller.onInit();
  addTearDown(harness.controller.onClose);
  await pumpEventQueue();
  return harness;
}

extension on LiveDistanceFixture {
  void beat(int bpm, {LiveHrPhase phase = LiveHrPhase.fresh}) => live.value =
      LiveHrState(phase: phase, bpm: bpm, sampledAt: clock.now);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => registerFallbackValue(_fallbackSession()));

  group('load', () {
    test('starts the run on the fixture numbers', () async {
      final harness = await _loaded(
        fixture: recordingFixture(stillSinceSec: 2),
      );
      final controller = harness.controller;

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.state, LiveDistanceState.recording);
      expect(controller.session?.sportId, 'run');
      expect(controller.sessionState, WorkoutSessionState.recording);
      expect(controller.elapsedSec, 1476);
      expect(controller.distanceM, 4320);
      expect(controller.paceSecPerKm, 342);
      expect(controller.averagePaceSecPerKm, 341);
      expect(controller.steps, 3020);
      expect(controller.kcal, 238);
      expect(controller.averageBpm, 148);
      expect(controller.gpsAccuracyM, 4);
      expect(controller.gpsWeak, isFalse);
      expect(controller.usesSteps, isFalse);
      expect(controller.batteryPercent.value, 84);
      expect(controller.offline, isFalse);
      expect(controller.notSaved.value, isFalse);
      expect(controller.stillSec, 2);
    });

    test('maps the strap heart rate onto the shared zone model', () async {
      final harness = await _loaded();
      final controller = harness.controller;

      expect(controller.zone, 4);
    });

    test('a heart rate that is no longer live shows no zone', () async {
      final harness = await _loaded();
      expect(harness.controller.zone, 4);
      expect(harness.controller.liveBpm, 152);

      harness.controller.live.value = LiveHrState(
        phase: LiveHrPhase.stale,
        bpm: 152,
        sampledAt: harness.clock.now,
      );

      expect(harness.controller.liveBpm, isNull);
      expect(harness.controller.zone, isNull);
    });

    test('uploads the started workout', () async {
      final harness = await _loaded();

      final sessions = verify(
        () => harness.uploader.upsert(any(), captureAny()),
      ).captured.cast<WorkoutSession>();
      expect(sessions, hasLength(1));
      expect(sessions.single.state, WorkoutSessionState.recording);
      expect(harness.controller.clientId, startsWith('w_'));
    });

    test(
      'falls back to the sport defaults when the setup read fails',
      () async {
        final harness = LiveDistanceFixture.create();
        when(
          () => harness.setupStorage.read(any()),
        ).thenThrow(Exception('storage'));
        await harness.controller.load();

        expect(harness.controller.status.value, LoadStatus.ready);
        expect(harness.controller.setup.value.outdoor, isTrue);
      },
    );

    test('keeps the screen ready when the strap battery fails', () async {
      final harness = LiveDistanceFixture.create();
      when(() => harness.band.savedBattery()).thenThrow(Exception('strap'));
      await harness.controller.load();

      expect(harness.controller.status.value, LoadStatus.ready);
      expect(harness.controller.batteryPercent.value, isNull);
      expect(harness.controller.state, LiveDistanceState.recording);
    });

    test('fails the screen when the recording source cannot start', () async {
      final harness = LiveDistanceFixture.create(startFails: true);
      await harness.controller.load();

      expect(harness.controller.status.value, LoadStatus.failed);
      expect(harness.controller.session, isNull);
      expect(harness.controller.state, LiveDistanceState.recording);
      verifyNever(() => harness.uploader.upsert(any(), any()));
    });

    test('reopening the page attaches to the running workout', () async {
      final harness = await _loaded();
      final first = harness.controller;
      harness.clock.advance(const Duration(seconds: 60));
      await first.pause();
      final startedAt = first.startedAt;
      final clientId = first.clientId;

      final reopened = LiveDistanceController(
        sport: sportById('run')!,
        recorder: harness.recorder,
        liveHr: harness.liveHr,
        band: harness.band,
        setupStorage: harness.setupStorage,
        connectivity: harness.connectivity,
        now: () => harness.clock.now,
        locationAllowed: () async => true,
        requestLocationPermission: () async => true,
      );
      await reopened.load();
      await pumpEventQueue();

      expect(reopened.startedAt, startedAt);
      expect(reopened.clientId, clientId);
      expect(reopened.sessionState, WorkoutSessionState.paused);
      expect(reopened.session!.pauses, hasLength(1));
      expect(reopened.status.value, LoadStatus.ready);

      final ids = verify(
        () => harness.uploader.upsert(captureAny(), any()),
      ).captured.whereType<String>();
      expect(ids, everyElement(clientId));
    });
  });

  group('pause and resume', () {
    test('pauses, freezes elapsed time and shows the paused frame', () async {
      final harness = await _loaded();
      harness.clock.advance(const Duration(seconds: 60));
      await harness.controller.pause();

      expect(harness.controller.state, LiveDistanceState.paused);
      expect(harness.controller.sessionState, WorkoutSessionState.paused);
      expect(harness.controller.elapsedSec, 1536);

      harness.clock.advance(const Duration(seconds: 84));
      expect(harness.controller.elapsedSec, 1536);
      expect(harness.controller.pausedSec, 84);
      expect(harness.controller.state, LiveDistanceState.paused);
    });

    test('uploads the pause', () async {
      final harness = await _loaded();
      await harness.controller.pause();
      await pumpEventQueue();

      final sessions = verify(
        () => harness.uploader.upsert(any(), captureAny()),
      ).captured.cast<WorkoutSession>();
      expect(sessions, hasLength(2));
      expect(sessions.last.state, WorkoutSessionState.paused);
    });

    test('reports the heart-rate drop since the pause', () async {
      final harness = await _open(bpm: 152);
      harness.clock.advance(const Duration(seconds: 60));
      await harness.controller.pause();
      harness.beat(118);

      expect(harness.controller.pauseHrDropBpm, 34);
      expect(LiveDistanceCopy.pausedChipText(126, -3), '126 \u00b7 +3');
    });

    test('a stale rate before a pause made elsewhere is no drop', () async {
      final harness = await _open(bpm: 170);
      harness.beat(170, phase: LiveHrPhase.stale);

      await harness.recorder.pause();
      harness.beat(120);

      expect(harness.controller.state, LiveDistanceState.paused);
      expect(harness.controller.liveBpm, 120);
      expect(harness.controller.pauseHrDropBpm, isNull);
    });

    test('a pause made elsewhere reports the drop, once per pause', () async {
      final harness = await _open(bpm: 170);

      await harness.recorder.pause();
      harness.beat(120);
      expect(harness.controller.pauseHrDropBpm, 50);
      harness.beat(120, phase: LiveHrPhase.stale);
      expect(harness.controller.pauseHrDropBpm, isNull);
      harness.beat(125);
      expect(harness.controller.pauseHrDropBpm, 45);

      await harness.recorder.resume();
      expect(harness.controller.pauseHrDropBpm, isNull);
      await harness.recorder.pause();
      harness.beat(118);
      expect(harness.controller.pauseHrDropBpm, 7);
    });

    test('a page opened on a paused workout has no drop', () async {
      final harness = await _loaded(bpm: 170);
      await harness.recorder.pause();
      harness.controller.onInit();
      addTearDown(harness.controller.onClose);
      await pumpEventQueue();
      harness.beat(120);

      expect(harness.controller.state, LiveDistanceState.paused);
      expect(harness.controller.pauseHrDropBpm, isNull);
    });

    test('resumes and keeps counting elapsed time', () async {
      final harness = await _loaded();
      harness.clock.advance(const Duration(seconds: 60));
      await harness.controller.pause();
      harness.clock.advance(const Duration(seconds: 84));
      await harness.controller.resume();

      expect(harness.controller.state, LiveDistanceState.recording);
      expect(harness.controller.elapsedSec, 1536);
      harness.clock.advance(const Duration(seconds: 60));
      await harness.controller.pause();
      expect(harness.controller.elapsedSec, 1596);
      expect(harness.controller.session?.pauses, hasLength(2));
      expect(harness.controller.session?.pauses.last.endedAt, isNull);
      expect(harness.controller.session?.pauses.first.endedAt, isNotNull);
    });
  });

  group('stop', () {
    test('Stop asks first and the workout keeps recording', () async {
      final harness = await _loaded();
      harness.controller.askEnd();
      harness.clock.advance(const Duration(seconds: 10));

      expect(harness.controller.endAsked.value, isTrue);
      expect(harness.controller.sessionState, WorkoutSessionState.recording);
      expect(harness.controller.elapsedSec, 1486);

      harness.controller.cancelEnd();
      expect(harness.controller.endAsked.value, isFalse);
      expect(harness.controller.sessionState, WorkoutSessionState.recording);
    });

    test('ending opens the summary while the upload still runs', () async {
      final opened = <String>[];
      final harness = LiveDistanceFixture.create(openSummary: opened.add);
      await harness.controller.load();
      final clientId = harness.controller.clientId;
      final upload = Completer<WorkoutSession>();
      when(
        () => harness.uploader.upsert(any(), any()),
      ).thenAnswer((_) => upload.future);

      await harness.controller.stop();

      expect(harness.controller.sessionState, WorkoutSessionState.finished);
      expect(harness.controller.session?.endedAt, harness.clock.now);
      expect(opened, [clientId]);
    });

    test('a second tap on End opens the summary once', () async {
      final opened = <String>[];
      final harness = LiveDistanceFixture.create(openSummary: opened.add);
      await harness.controller.load();

      await Future.wait([harness.controller.stop(), harness.controller.stop()]);

      expect(opened, hasLength(1));
    });
  });

  group('upload failure', () {
    test('shows notSaved and clears it on retry', () async {
      final harness = LiveDistanceFixture.create();
      var fail = true;
      when(() => harness.uploader.upsert(any(), any())).thenAnswer((
        invocation,
      ) async {
        if (fail) throw _uploadFailure();
        return invocation.positionalArguments[1] as WorkoutSession;
      });
      await harness.controller.load();

      expect(harness.controller.notSaved.value, isTrue);
      expect(harness.controller.state, LiveDistanceState.notSaved);
      expect(harness.controller.status.value, LoadStatus.ready);

      fail = false;
      await harness.controller.retry();
      expect(harness.controller.notSaved.value, isFalse);
      expect(harness.controller.state, LiveDistanceState.recording);
      verify(() => harness.uploader.upsert(any(), any())).called(2);
    });

    test(
      'a pause that fails to upload keeps the paused frame and flags it',
      () async {
        final harness = await _loaded();
        when(
          () => harness.uploader.upsert(any(), any()),
        ).thenThrow(_uploadFailure());
        await harness.controller.pause();
        await pumpEventQueue();

        expect(harness.controller.state, LiveDistanceState.paused);
        expect(harness.controller.notSaved.value, isTrue);
      },
    );
  });

  group('GPS', () {
    test('weak GPS draws the steps estimate', () async {
      final harness = await _loaded(fixture: recordingFixture(accuracyM: 48));

      expect(harness.controller.state, LiveDistanceState.gpsWeak);
      expect(harness.controller.gpsAccuracyM, 48);
      expect(harness.controller.usesSteps, isTrue);
      expect(harness.controller.distanceApproximate, isTrue);
      expect(harness.controller.distanceM, 4300);
      expect(harness.controller.paceSecPerKm, 350);
    });

    test('a 25 metre fix is still good', () async {
      final harness = await _loaded(
        fixture: recordingFixture(accuracyM: 25, stillSinceSec: 2),
      );

      expect(harness.controller.gpsWeak, isFalse);
      expect(harness.controller.state, LiveDistanceState.recording);
      expect(harness.controller.distanceM, 4320);
      expect(harness.controller.paceSecPerKm, 342);
    });

    test('the pace clears once the route has stood still', () async {
      final moving = await _loaded(fixture: recordingFixture(stillSinceSec: 14));
      expect(moving.controller.paceSecPerKm, 342);

      final still = await _loaded(fixture: recordingFixture(stillSinceSec: 15));
      expect(still.controller.paceSecPerKm, isNull);
      expect(still.controller.averagePaceSecPerKm, 341);
      expect(still.controller.distanceM, 4320);
    });

    test('finding GPS hides distance until the phone has a fix', () async {
      final harness = await _loaded(fixture: recordingFixture(finding: true));

      expect(harness.controller.state, LiveDistanceState.findingGps);
      expect(harness.controller.findingGps, isTrue);
      expect(harness.controller.gpsAccuracyM, isNull);
      expect(harness.controller.elapsedSec, 42);
      expect(harness.controller.distanceM, isNull);
      expect(harness.controller.paceSecPerKm, isNull);
      expect(harness.controller.steps, isNull);
      expect(harness.controller.kcal, isNull);
      expect(harness.controller.averageBpm, 141);
    });
  });

  group('location permission', () {
    test('location off draws the steps estimate', () async {
      final harness = await _loaded(locationAllowed: false);

      expect(harness.controller.state, LiveDistanceState.locationOff);
      expect(harness.controller.locationOff, isTrue);
      expect(harness.controller.usesSteps, isTrue);
      expect(harness.controller.distanceM, 4300);
      expect(harness.controller.paceSecPerKm, 350);
    });

    test('the page follows the GPS stream, not a late system answer', () async {
      // The phone still answers "on" when asked right after the switch.
      final harness = LiveDistanceFixture.create();
      harness.controller.onInit();
      await pumpEventQueue();
      expect(harness.controller.state, LiveDistanceState.recording);

      harness.recorder.positionFailed.value = true;
      await pumpEventQueue();
      expect(harness.controller.state, LiveDistanceState.locationOff);

      harness.recorder.positionFailed.value = false;
      await pumpEventQueue();
      expect(harness.controller.state, LiveDistanceState.recording);
      harness.controller.onClose();
    });

    test('a paused workout outranks location off', () async {
      final harness = await _loaded(locationAllowed: false);
      await harness.controller.pause();

      expect(harness.controller.state, LiveDistanceState.paused);
    });

    test('requesting the permission clears the frame', () async {
      final harness = await _loaded(locationAllowed: false);
      expect(harness.controller.state, LiveDistanceState.locationOff);

      await harness.controller.requestLocation();
      expect(harness.controller.locationGranted.value, isTrue);
      expect(harness.controller.state, LiveDistanceState.recording);
    });

    test('outdoor off never asks for location and draws step distance', () async {
      var requests = 0;
      final harness = await _loaded(
        setup: const WorkoutSetup(outdoor: false),
        requestLocationPermission: () async {
          requests++;
          return true;
        },
      );
      final controller = harness.controller;

      expect(controller.locationOff, isFalse);
      expect(controller.usesSteps, isTrue);
      expect(controller.distanceM, 4300);
      expect(controller.paceSecPerKm, 350);
      expect(controller.locationGranted.value, isTrue);
      expect(controller.findingGps, isFalse);
      expect(harness.recorder.current?.outdoor, isFalse);
      expect(harness.recorder.current?.findingGps, isFalse);

      await controller.requestLocation();

      expect(requests, 0);
      expect(controller.state, LiveDistanceState.recording);
    });
  });

  group('auto pause', () {
    test('still and in zone 1 offers to end the workout', () async {
      final harness = await _loaded(bpm: 96);

      expect(harness.controller.zone, 1);
      expect(harness.controller.state, LiveDistanceState.autoPaused);
    });

    test('the offer waits for the still window', () async {
      final harness = await _loaded(
        fixture: recordingFixture(stillSinceSec: 300),
        bpm: 96,
      );

      expect(harness.controller.state, LiveDistanceState.recording);
    });

    test('the offer waits for a resting heart rate', () async {
      final harness = await _loaded(bpm: 152);

      expect(harness.controller.state, LiveDistanceState.recording);
    });

    test('the offer stays while the heart rate jitters', () async {
      final harness = await _open(bpm: 96);
      final controller = harness.controller;
      harness.beat(111);
      expect(controller.zone, 1);
      expect(controller.state, LiveDistanceState.autoPaused);

      harness.beat(112);
      expect(controller.zone, 2);
      expect(controller.state, LiveDistanceState.autoPaused);
      harness.beat(111);
      expect(controller.state, LiveDistanceState.autoPaused);
    });

    test('movement takes the offer back until the next stop', () async {
      final harness = await _open(bpm: 96);
      final controller = harness.controller;
      expect(controller.state, LiveDistanceState.autoPaused);
      harness.beat(152);
      expect(controller.state, LiveDistanceState.autoPaused);

      harness.recorder.recording.value = harness.recorder.current!.copyWith(
        stillSince: harness.clock.now,
      );
      expect(controller.state, LiveDistanceState.recording);

      harness.clock.advance(const Duration(minutes: 8));
      expect(controller.state, LiveDistanceState.recording);
      harness.beat(96);
      expect(controller.state, LiveDistanceState.autoPaused);
    });

    test('keep going dismisses the offer', () async {
      final harness = await _loaded(bpm: 96);
      harness.controller.keepGoing();

      expect(harness.controller.state, LiveDistanceState.recording);
    });

    test('end at still stops the workout where movement stopped', () async {
      final opened = <String>[];
      final harness = LiveDistanceFixture.create(
        bpm: 96,
        openSummary: opened.add,
      );
      await harness.controller.load();
      await harness.controller.endAtStill();

      expect(opened, [harness.controller.clientId]);
      expect(harness.controller.sessionState, WorkoutSessionState.finished);
      expect(
        harness.controller.session?.endedAt,
        harness.clock.now.subtract(const Duration(seconds: 482)),
      );
      expect(harness.controller.elapsedSec, 994);
    });
  });

  group('map view', () {
    test('the map expands above the recording frame', () async {
      final harness = await _loaded();
      harness.controller.toggleMap();

      expect(harness.controller.state, LiveDistanceState.mapView);
      harness.controller.toggleMap();
      expect(harness.controller.state, LiveDistanceState.recording);
    });
  });

  group('feedback', () {
    test('pause, resume and end are felt once each', () async {
      final felt = recordHaptics();
      final harness = LiveDistanceFixture.create(openSummary: (_) {});
      final controller = harness.controller;
      await controller.load();
      expect(felt, isEmpty, reason: 'opening the page is silent');

      await controller.pause();
      await controller.pause();
      expect(felt, [actionTick]);

      await controller.resume();
      await controller.resume();
      expect(felt, [actionTick, lightTick]);

      await Future.wait([controller.stop(), controller.stop()]);
      expect(felt, [actionTick, lightTick, successTick]);
    });

    test('ending at the still moment is felt once', () async {
      final felt = recordHaptics();
      final harness = LiveDistanceFixture.create(openSummary: (_) {});
      await harness.controller.load();

      await harness.controller.endAtStill();

      expect(harness.controller.sessionState, WorkoutSessionState.finished);
      expect(felt, [successTick]);
    });

    test('changes made elsewhere are silent', () async {
      final felt = recordHaptics();
      final harness = LiveDistanceFixture.create(openSummary: (_) {});
      harness.controller.onInit();
      addTearDown(harness.controller.onClose);
      await pumpEventQueue();

      await harness.recorder.pause();
      await harness.recorder.resume();
      await harness.recorder.stopAtStill();
      await pumpEventQueue();

      expect(felt, isEmpty);
    });

    test('a pause in the background is silent', () async {
      final felt = recordHaptics();
      final harness = await _loaded();
      moveAppTo(AppLifecycleState.paused);

      await harness.controller.pause();
      moveAppTo(AppLifecycleState.resumed);
      await pumpEventQueue();

      expect(harness.controller.sessionState, WorkoutSessionState.paused);
      expect(felt, isEmpty);
    });

    test('a zone that settles is felt once', () async {
      final felt = recordHaptics();
      final harness = LiveDistanceFixture.create();
      harness.controller.onInit();
      addTearDown(harness.controller.onClose);
      await pumpEventQueue();

      for (var second = 0; second < 30; second++) {
        harness.clock.advance(const Duration(seconds: 1));
        harness.live.value = LiveHrState(
          phase: LiveHrPhase.fresh,
          bpm: second < 3 ? 152 : 140,
          sampledAt: harness.clock.now,
        );
      }

      expect(felt, [lightTick]);
    });
  });

  group('priority', () {
    test('offline outranks notSaved', () async {
      final harness = LiveDistanceFixture.create(offline: true);
      when(
        () => harness.uploader.upsert(any(), any()),
      ).thenThrow(_uploadFailure());
      await harness.controller.load();

      expect(harness.controller.notSaved.value, isTrue);
      expect(harness.controller.state, LiveDistanceState.offline);

      harness.offline.value = false;
      expect(harness.controller.state, LiveDistanceState.notSaved);
    });

    test('gps weak outranks offline', () async {
      final harness = await _loaded(
        fixture: recordingFixture(accuracyM: 48),
        offline: true,
      );

      expect(harness.controller.state, LiveDistanceState.gpsWeak);
    });
  });
}
