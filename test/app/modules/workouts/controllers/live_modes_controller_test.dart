import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/modules/workouts/controllers/live_modes_controller.dart';

import '../live_distance_test_support.dart';
import '../live_modes_test_support.dart';

/// A strength fixture with the last set 30 s ago, so a 90 s rest still runs.
WorkoutSeed _restFixture() => recordingFixture(
  elapsedSec: 1476,
  events: const [
    {
      'type': 'set',
      'n': 1,
      'reps': 10,
      'kg': 60,
      'durationSec': 48,
      'atSec': 1446,
    },
  ],
);

/// A strength fixture with the last set 126 s ago, so its rest is over.
WorkoutSeed _setFixture() => recordingFixture(
  elapsedSec: 1476,
  events: const [
    {
      'type': 'set',
      'n': 1,
      'reps': 10,
      'kg': 60,
      'durationSec': 48,
      'atSec': 1350,
    },
  ],
);

const WorkoutSetup _mindSetup = WorkoutSetup(
  mindMode: MindBodyMode.time,
  mindTimeSec: 2700,
  quietStrap: true,
);

LiveModesFixture _loadedMind(FakeAsync async) {
  final harness = LiveModesFixture.create(
    sportId: 'yoga',
    bpm: 62,
    setup: _mindSetup,
  );
  unawaited(harness.controller.load());
  async.flushMicrotasks();
  return harness;
}

Future<LiveModesFixture> _loaded({
  String sportId = 'strength',
  WorkoutSeed? fixture,
  bool startFails = false,
  WorkoutSetup? setup,
  int? bpm = 152,
  LiveHrPhase phase = LiveHrPhase.fresh,
  bool uploadFails = false,
  bool notesFail = false,
  bool batteryFails = false,
  TestClock? clock,
}) async {
  final harness = LiveModesFixture.create(
    sportId: sportId,
    fixture: fixture,
    startFails: startFails,
    setup: setup,
    bpm: bpm,
    phase: phase,
    uploadFails: uploadFails,
    notesFail: notesFail,
    batteryFails: batteryFails,
    clock: clock,
  );
  await harness.controller.load();
  return harness;
}

void main() {
  setUpAll(() => registerFallbackValue(liveFallbackSession()));

  group('load', () {
    test(
      'the workout time runs with the clock, with no sensor update',
      () async {
        final harness = await _loaded();
        final controller = harness.controller;

        harness.clock.advance(const Duration(seconds: 5));

        expect(controller.elapsedSec, 1481);
      },
    );

    test(
      'starts the workout on the fixture values and the setup plan',
      () async {
        final harness = await _loaded();
        final controller = harness.controller;

        expect(controller.status.value, LoadStatus.ready);
        expect(controller.session?.sportId, 'strength');
        expect(controller.session?.sportFamily, WorkoutSportFamily.strength);
        expect(controller.session?.plan?.sets, 4);
        expect(controller.session?.plan?.restSec, 90);
        expect(controller.session?.plan?.exercise, 'Bench press');
        expect(controller.clientId, startsWith('w_'));
        expect(controller.elapsedSec, 1476);
        expect(controller.steps, 3020);
        expect(controller.kcal, 238);
        expect(controller.averageBpm, 148);
        expect(controller.peakBpm, 176);
        expect(controller.startBpm, 76);
        expect(controller.zoneMinutes, [1, 3, 12, 7, 2]);
        expect(controller.exercise, 'Bench press');
        expect(controller.batteryPercent.value, 84);
        expect(controller.zone, 4);
        expect(controller.note, 'steady');
        verify(() => harness.uploader.upsert(any(), any())).called(1);
        verify(() => harness.liveHr.startMonitoring()).called(1);
      },
    );

    test('a recording that cannot start leaves the page failed', () async {
      final harness = await _loaded(startFails: true);
      final controller = harness.controller;

      expect(controller.status.value, LoadStatus.failed);
      expect(controller.session, isNull);
      verifyNever(() => harness.uploader.upsert(any(), any()));
    });

    test('reopening the page attaches to the running workout', () async {
      final harness = await _loaded();
      final first = harness.controller;
      harness.clock.advance(const Duration(seconds: 60));
      await first.lap();
      await first.pause();
      final startedAt = first.session?.startedAt;
      final clientId = first.clientId;

      final reopened = LiveModesController(
        sport: sportById('strength')!,
        recorder: harness.recorder,
        liveHr: harness.liveHr,
        band: harness.band,
        setupStorage: harness.setupStorage,
        notes: harness.notes,
        now: () => harness.clock.now,
      );
      await reopened.load();

      expect(reopened.session?.startedAt, startedAt);
      expect(reopened.clientId, clientId);
      expect(reopened.sessionState, WorkoutSessionState.paused);
      expect(reopened.session!.laps, hasLength(first.session!.laps.length));
      expect(reopened.session!.pauses, hasLength(1));
      expect(reopened.status.value, LoadStatus.ready);

      final ids = verify(
        () => harness.uploader.upsert(captureAny(), any()),
      ).captured.whereType<String>();
      expect(ids, everyElement(clientId));
    });

    test('a notes failure keeps the page ready with no note', () async {
      final harness = await _loaded(notesFail: true);
      final controller = harness.controller;

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.dayNotes.value, isNull);
      expect(controller.note, isNull);
    });

    test('a battery failure keeps the page ready with no battery', () async {
      final harness = await _loaded(batteryFails: true);
      final controller = harness.controller;

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.batteryPercent.value, isNull);
    });
  });

  group('mode and state', () {
    test('a distance sport runs the interval frame', () async {
      final harness = await _loaded(sportId: 'run');
      final controller = harness.controller;

      expect(controller.mode, LiveMode.runIntervals);
      expect(controller.state, LiveModesState.runIntervals);
      expect(controller.note, 'hold it');
    });

    test('an indoor machine runs the heart-rate frame', () async {
      final harness = await _loaded(
        sportId: 'elliptical',
        setup: const WorkoutSetup(
          goal: DistanceGoal.zone,
          zoneLow: 3,
          zoneHigh: 3,
          timeSec: 1200,
        ),
      );
      final controller = harness.controller;

      expect(controller.mode, LiveMode.indoorCardio);
      expect(controller.state, LiveModesState.indoorCardio);
      expect(controller.targetZoneLow, 3);
      expect(controller.targetZoneHigh, 3);
      expect(controller.inZoneMinutes, 12);
      expect(controller.zoneGoalMinutes, 20);
      expect(controller.note, 'in the zone');
    });

    test('a strength plan starts on its rests', () async {
      final harness = await _loaded();
      expect(harness.controller.mode, LiveMode.strengthRest);
    });

    test('strength without a plan runs the set frame', () async {
      final harness = await _loaded(
        setup: const WorkoutSetup(strengthMode: StrengthMode.open),
      );
      expect(harness.controller.mode, LiveMode.strengthSet);
    });

    test('the hiit sport runs the rounds frame', () async {
      final harness = await _loaded(sportId: 'hiit');
      final controller = harness.controller;

      expect(controller.mode, LiveMode.hiit);
      expect(controller.state, LiveModesState.hiit);
      expect(controller.hiitRounds, 8);
      expect(controller.hiitCycleSec, 30);
      expect(controller.hiitRound, 8);
      expect(controller.hiitWorkLeftSec, 14);
      expect(controller.hiitRestLeftSec, 0);
      expect(controller.lastRoundPeakBpm, 176);
      expect(controller.roundPeaks.map((peak) => peak.bpm), [
        162,
        168,
        172,
        176,
      ]);
      expect(controller.note, 'last push');
    });

    test('a mind and body session lights and dims', () async {
      final harness = await _loaded(
        sportId: 'yoga',
        bpm: 62,
        setup: const WorkoutSetup(
          mindMode: MindBodyMode.time,
          mindTimeSec: 2700,
          quietStrap: true,
        ),
      );
      final controller = harness.controller;

      expect(controller.mode, LiveMode.mindBody);
      expect(controller.state, LiveModesState.mindBody);
      expect(controller.note, 'settling');
      expect(controller.mindTargetMinutes, 45);
      expect(controller.quietStrap, isTrue);
      expect(controller.bpmDownFromStart, 14);

      controller.dim();
      expect(controller.state, LiveModesState.mindBodyDimmed);
      expect(controller.note, isNull);

      controller.wake();
      expect(controller.state, LiveModesState.mindBody);
      controller.onClose();
    });

    group('dim timer', () {
      test('a lit mind and body screen dims after ten seconds', () {
        fakeAsync((async) {
          final controller = _loadedMind(async).controller;
          expect(controller.state, LiveModesState.mindBody);

          async.elapse(const Duration(seconds: 9));
          expect(controller.state, LiveModesState.mindBody);

          async.elapse(const Duration(seconds: 1));
          expect(controller.dimmed.value, isTrue);
          expect(controller.state, LiveModesState.mindBodyDimmed);
        });
      });

      test('wake lights the screen and dims again after ten seconds', () {
        fakeAsync((async) {
          final controller = _loadedMind(async).controller;
          async.elapse(LiveModesController.dimDelay);
          expect(controller.dimmed.value, isTrue);

          controller.wake();
          expect(controller.state, LiveModesState.mindBody);

          async.elapse(const Duration(seconds: 9));
          expect(controller.state, LiveModesState.mindBody);

          async.elapse(const Duration(seconds: 1));
          expect(controller.dimmed.value, isTrue);
          expect(controller.state, LiveModesState.mindBodyDimmed);
        });
      });

      test('leaving the lit mode before ten seconds does not dim', () {
        fakeAsync((async) {
          final harness = _loadedMind(async);
          final controller = harness.controller;
          async.elapse(const Duration(seconds: 5));

          controller.live.value = LiveHrState(
            phase: LiveHrPhase.idle,
            sampledAt: harness.clock.now,
          );
          expect(controller.state, LiveModesState.strapAway);

          async.elapse(const Duration(seconds: 10));
          expect(controller.dimmed.value, isFalse);
          expect(controller.state, LiveModesState.strapAway);
        });
      });

      test('pausing before ten seconds cancels the dim', () {
        fakeAsync((async) {
          final controller = _loadedMind(async).controller;
          async.elapse(const Duration(seconds: 5));

          unawaited(controller.pause());
          async.flushMicrotasks();
          expect(controller.sessionState, WorkoutSessionState.paused);

          async.elapse(const Duration(seconds: 10));
          expect(controller.dimmed.value, isFalse);
          expect(controller.state, LiveModesState.mindBody);
        });
      });

      test('ending before ten seconds cancels the dim', () {
        fakeAsync((async) {
          final controller = _loadedMind(async).controller;
          async.elapse(const Duration(seconds: 5));

          unawaited(controller.stop());
          async.flushMicrotasks();
          expect(controller.sessionState, WorkoutSessionState.finished);

          async.elapse(const Duration(seconds: 10));
          expect(controller.dimmed.value, isFalse);
        });
      });

      test('closing before ten seconds cancels the dim', () {
        fakeAsync((async) {
          final controller = _loadedMind(async).controller;
          async.elapse(const Duration(seconds: 5));

          controller.onClose();
          async.flushMicrotasks();

          async.elapse(const Duration(seconds: 10));
          expect(controller.dimmed.value, isFalse);
        });
      });
    });

    test('a game runs the period frame', () async {
      final harness = await _loaded(sportId: 'football');
      final controller = harness.controller;

      expect(controller.mode, LiveMode.games);
      expect(controller.state, LiveModesState.games);
      expect(controller.note, 'in it');
      expect(controller.periodCount, 2);
      expect(controller.periodMinutes, 45);
      expect(controller.currentPeriod, 1);
      expect(controller.periodLeftSec, 1224);
      expect(controller.effort, 3);
      expect(controller.hardMinutes, 9);
    });

    test('the other family falls back to the indoor frame', () async {
      final harness = await _loaded(sportId: 'martial_arts');
      expect(harness.controller.mode, LiveMode.indoorCardio);
    });

    test('a period split without a fixed count has no period count', () async {
      final harness = await _loaded(
        sportId: 'football',
        setup: const WorkoutSetup(
          gameMode: GameMode.periods,
          gameSplit: PeriodSplit.periods,
          periodMin: 12,
        ),
      );

      expect(harness.controller.periodCount, isNull);
    });
  });

  group('strap away', () {
    test('a strap that is not streaming shows the strap frame', () async {
      final harness = await _loaded(phase: LiveHrPhase.idle, bpm: null);
      final controller = harness.controller;

      expect(controller.strapAway, isTrue);
      expect(controller.state, LiveModesState.strapAway);
      expect(controller.note, 'fills in later');
      expect(controller.bpm, isNull);
      expect(controller.zone, isNull);
    });

    test('a stale heart rate keeps its number but shows no zone', () async {
      final harness = await _loaded(phase: LiveHrPhase.stale);

      expect(harness.controller.bpm, 152);
      expect(harness.controller.liveBpm, isNull);
      expect(harness.controller.zone, isNull);
    });

    test('a stale strap shows the strap frame', () async {
      final harness = await _loaded(phase: LiveHrPhase.stale);
      expect(harness.controller.state, LiveModesState.strapAway);
    });

    test('the strap frame wins over every mode frame', () async {
      final harness = await _loaded(
        fixture: _restFixture(),
        phase: LiveHrPhase.idle,
      );

      expect(harness.controller.state, LiveModesState.strapAway);
    });
  });

  group('strength', () {
    test('a running rest counts down from the last set', () async {
      final harness = await _loaded(fixture: _restFixture());
      final controller = harness.controller;

      expect(controller.state, LiveModesState.strengthRest);
      expect(controller.restLeftSec, 60);
      expect(controller.setsDone, 1);
      expect(controller.currentSet, 2);
      expect(controller.setsTotal, 4);
      expect(controller.setRestSec, 90);
      expect(controller.setRows.single.n, 1);
      expect(controller.setRows.single.durationSec, 48);
      expect(controller.setRows.single.reps, 10);
      expect(controller.setRows.single.kg, 60);
      expect(controller.lastSetReps, 10);
      expect(controller.lastSetKg, 60);
      expect(controller.downFromPeakBpm, 24);
    });

    test('the rest button adds thirty seconds', () async {
      final harness = await _loaded(fixture: _restFixture());
      final controller = harness.controller;

      controller.extendRest();

      expect(controller.restLeftSec, 90);
      expect(controller.state, LiveModesState.strengthRest);
    });

    test('a rest that is over shows the set frame', () async {
      final harness = await _loaded(fixture: _restFixture());
      final controller = harness.controller;

      harness.clock.advance(const Duration(seconds: 60));

      expect(controller.restLeftSec, 0);
      expect(controller.state, LiveModesState.strengthSet);
    });

    test('the set clock runs from the rest after the last set', () async {
      final harness = await _loaded(fixture: _setFixture());
      final controller = harness.controller;

      expect(controller.state, LiveModesState.strengthSet);
      expect(controller.restLeftSec, 0);
      expect(controller.setElapsedSec, 36);
      expect(controller.exercise, 'Bench press');
    });

    test('the sheet opens over the rest with the last set values', () async {
      final harness = await _loaded(fixture: _restFixture());
      final controller = harness.controller;

      controller.openLog();

      expect(controller.state, LiveModesState.strengthLog);
      expect(controller.logReps.value, 10);
      expect(controller.logKg.value, 60);

      controller.setLogReps(11);
      controller.setLogKg(62);
      expect(controller.logReps.value, 11);
      expect(controller.logKg.value, 62);

      controller.closeLog();
      expect(controller.state, LiveModesState.strengthRest);
    });

    test('saving the sheet records a finished set', () async {
      final harness = await _loaded(fixture: _setFixture());
      final controller = harness.controller;

      controller.openLog();
      controller.setLogReps(11);
      controller.saveSet();
      await Future<void>.delayed(Duration.zero);

      final sets = controller.session!.events
          .where((event) => event.type == WorkoutEventType.set)
          .toList();
      expect(sets, hasLength(2));
      expect(sets.last.n, 2);
      expect(sets.last.reps, 11);
      expect(sets.last.kg, 60);
      expect(sets.last.durationSec, 36);
      expect(controller.logOpen.value, isFalse);
      expect(controller.currentSet, 3);
      verify(
        () => harness.uploader.upsert(any(), any()),
      ).called(greaterThan(1));
    });
  });

  group('interval plan', () {
    test(
      'reads the reps done and the metres left of the current rep',
      () async {
        final harness = await _loaded(
          sportId: 'run',
          fixture: recordingFixture(elapsedSec: 1476, distanceM: 1040),
        );
        final controller = harness.controller;

        expect(controller.session?.plan?.reps, 6);
        expect(controller.session?.plan?.restSec, 90);
        expect(controller.repCount, 6);
        expect(controller.repDistanceM, 400);
        expect(controller.intervalRestSec, 90);
        expect(controller.repsDone, 2);
        expect(controller.currentRep, 3);
        expect(controller.repDistanceLeftM, 160);
        expect(controller.distanceKm, 1.04);
        expect(controller.repPaceSecPerKm, 342);
        expect(controller.repAvgPaceSecPerKm, 341);
      },
    );

    test('skipping a rep marks it', () async {
      final harness = await _loaded(sportId: 'run');
      final controller = harness.controller;

      await controller.markRep();

      expect(controller.repsDone, 3);
      expect(controller.currentRep, 4);
    });
  });

  group('games periods', () {
    test('ending a half starts the next period', () async {
      final harness = await _loaded(sportId: 'football');
      final controller = harness.controller;

      await controller.endPeriod();

      expect(controller.currentPeriod, 2);
      expect(controller.periodStart, harness.clock.now);
      expect(controller.session?.state, WorkoutSessionState.recording);
    });

    test('ending the last period stops the workout', () async {
      final harness = await _loaded(sportId: 'football');
      final controller = harness.controller;

      await controller.endPeriod();
      await controller.endPeriod();

      expect(controller.session?.state, WorkoutSessionState.finished);
    });
  });

  group('controls and upload', () {
    test('pause, lap, resume and stop change the session', () async {
      final harness = await _loaded(
        sportId: 'elliptical',
        fixture: recordingFixture(lapSecs: const []),
      );
      final controller = harness.controller;

      await controller.lap();
      expect(controller.session!.laps, hasLength(1));

      await controller.pause();
      expect(controller.sessionState, WorkoutSessionState.paused);

      await controller.resume();
      expect(controller.sessionState, WorkoutSessionState.recording);

      await controller.stop();
      expect(controller.sessionState, WorkoutSessionState.finished);
    });

    test('ending a saved workout opens its summary', () async {
      String? opened;
      bool? openedLocal;
      final harness = LiveModesFixture.create(
        openSummary: (id, {bool local = false}) {
          opened = id;
          openedLocal = local;
        },
      );
      await harness.controller.load();
      when(() => harness.uploader.upsert(any(), any())).thenAnswer((
        invocation,
      ) async {
        final session = invocation.positionalArguments[1] as WorkoutSession;
        return session.copyWith(id: 'act_saved');
      });

      await harness.controller.stop();

      expect(harness.controller.sessionState, WorkoutSessionState.finished);
      expect(opened, 'act_saved');
      expect(openedLocal, isFalse);
    });

    test('an unsaved finished workout opens the phone copy', () async {
      String? opened;
      bool? openedLocal;
      final harness = LiveModesFixture.create(
        uploadFails: true,
        openSummary: (id, {bool local = false}) {
          opened = id;
          openedLocal = local;
        },
      );
      await harness.controller.load();

      await harness.controller.stop();

      expect(harness.controller.notSaved.value, isTrue);
      expect(opened, harness.recorder.clientId);
      expect(openedLocal, isTrue);
    });

    test('a failed upload is kept for a retry', () async {
      final harness = await _loaded(uploadFails: true);
      final controller = harness.controller;

      expect(controller.notSaved.value, isTrue);

      when(() => harness.uploader.upsert(any(), any())).thenAnswer(
        (invocation) async =>
            invocation.positionalArguments[1] as WorkoutSession,
      );
      await controller.retry();

      expect(controller.notSaved.value, isFalse);
    });
  });

  group('timer helpers', () {
    final now = DateTime.utc(2026, 12, 11, 9);

    test('a rest counts down from its start', () {
      expect(
        LiveModesController.restLeftSecAt(
          now,
          restStart: now.subtract(const Duration(seconds: 30)),
          restSec: 90,
        ),
        60,
      );
      expect(
        LiveModesController.restLeftSecAt(
          now,
          restStart: now.subtract(const Duration(seconds: 30)),
          restSec: 90,
          addedSec: 30,
        ),
        90,
      );
      expect(
        LiveModesController.restLeftSecAt(now, restStart: null, restSec: 90),
        0,
      );
      expect(
        LiveModesController.restLeftSecAt(
          now,
          restStart: now.subtract(const Duration(seconds: 90)),
          restSec: 90,
        ),
        0,
      );
    });

    test('a set runs from the rest that follows the last set', () {
      expect(
        LiveModesController.setElapsedSecAt(
          now,
          startedAt: now.subtract(const Duration(seconds: 600)),
          lastSetAt: null,
          restSec: 90,
        ),
        600,
      );
      expect(
        LiveModesController.setElapsedSecAt(
          now,
          startedAt: now.subtract(const Duration(seconds: 600)),
          lastSetAt: now.subtract(const Duration(seconds: 126)),
          restSec: 90,
        ),
        36,
      );
      expect(
        LiveModesController.setElapsedSecAt(
          now,
          startedAt: now.subtract(const Duration(seconds: 600)),
          lastSetAt: now.subtract(const Duration(seconds: 30)),
          restSec: 90,
        ),
        0,
      );
    });

    test('the hiit round, work and rest follow the cycle', () {
      expect(LiveModesController.hiitRoundAt(0, cycleSec: 30, rounds: 8), 1);
      expect(LiveModesController.hiitRoundAt(29, cycleSec: 30, rounds: 8), 1);
      expect(LiveModesController.hiitRoundAt(30, cycleSec: 30, rounds: 8), 2);
      expect(LiveModesController.hiitRoundAt(1476, cycleSec: 30, rounds: 8), 8);
      expect(
        LiveModesController.hiitWorkLeftSecAt(0, cycleSec: 30, workSec: 20),
        20,
      );
      expect(
        LiveModesController.hiitWorkLeftSecAt(6, cycleSec: 30, workSec: 20),
        14,
      );
      expect(
        LiveModesController.hiitWorkLeftSecAt(20, cycleSec: 30, workSec: 20),
        0,
      );
      expect(
        LiveModesController.hiitRestLeftSecAt(20, cycleSec: 30, workSec: 20),
        10,
      );
      expect(
        LiveModesController.hiitRestLeftSecAt(29, cycleSec: 30, workSec: 20),
        1,
      );
      expect(
        LiveModesController.hiitRestLeftSecAt(0, cycleSec: 30, workSec: 20),
        0,
      );
    });

    test('a period counts down from its start', () {
      expect(
        LiveModesController.periodLeftSecAt(
          now,
          periodStart: now.subtract(const Duration(minutes: 32, seconds: 10)),
          periodSec: 2700,
        ),
        770,
      );
      expect(
        LiveModesController.periodLeftSecAt(
          now,
          periodStart: null,
          periodSec: 2700,
        ),
        0,
      );
    });

    test('a drop never goes below zero and needs both readings', () {
      expect(LiveModesController.dropFrom(118, 80), 38);
      expect(LiveModesController.dropFrom(118, 130), 0);
      expect(LiveModesController.dropFrom(null, 130), isNull);
      expect(LiveModesController.dropFrom(118, null), isNull);
    });

    test('zone minutes add the zones inside the range', () {
      expect(
        LiveModesController.zoneMinutesIn(
          const [1, 3, 12, 7, 2],
          low: 3,
          high: 3,
        ),
        12,
      );
      expect(
        LiveModesController.zoneMinutesIn(
          const [1, 3, 12, 7, 2],
          low: 4,
          high: 5,
        ),
        9,
      );
      expect(
        LiveModesController.zoneMinutesIn(const [1, 3], low: null, high: 3),
        0,
      );
      expect(
        LiveModesController.zoneMinutesIn(const [1, 3, 12], low: 2, high: 9),
        15,
      );
    });
  });

  group('skips', () {
    test('skipping the rest ends it and starts the set clock', () async {
      final clock = TestClock();
      final harness = await _loaded(fixture: _restFixture(), clock: clock);
      final controller = harness.controller;

      expect(controller.state, LiveModesState.strengthRest);
      expect(controller.restLeftSec, 60);
      clock.advance(const Duration(seconds: 20));
      expect(controller.setElapsedSec, 0);

      controller.skipRest();

      expect(controller.restLeftSec, 0);
      expect(controller.state, LiveModesState.strengthSet);
      clock.advance(const Duration(seconds: 5));
      expect(controller.setElapsedSec, 5);
    });

    test('skipping a rest that is already over changes nothing', () async {
      final harness = await _loaded(fixture: _setFixture());
      final controller = harness.controller;

      expect(controller.state, LiveModesState.strengthSet);
      controller.skipRest();

      expect(controller.state, LiveModesState.strengthSet);
    });

    test(
      'skipping a set records it without reps and starts its rest',
      () async {
        final harness = await _loaded(fixture: _setFixture());
        final controller = harness.controller;
        final before = controller.setsDone;

        controller.openLog();
        await controller.skipSet();

        expect(controller.logOpen.value, isFalse);
        expect(controller.setsDone, before + 1);
        expect(controller.lastSetReps, isNull);
        expect(controller.lastSetKg, isNull);
        expect(controller.restLeftSec, controller.setRestSec);
        expect(controller.state, LiveModesState.strengthRest);
      },
    );

    test('skipping an interval jumps to the other side of the cycle', () async {
      final harness = await _loaded(sportId: 'hiit');
      final controller = harness.controller;

      expect(controller.hiitWorkLeftSec, 14);
      controller.skipInterval();
      expect(controller.hiitRestLeftSec, 10);
      expect(controller.hiitRound, 8);

      controller.skipInterval();
      expect(controller.hiitWorkLeftSec, 20);

      controller.skipInterval();
      expect(controller.hiitRestLeftSec, 10);
      expect(controller.hiitRound, 8);
    });

    test('a skipped rest moves the set clock start forward', () {
      final started = DateTime.utc(2026, 1, 1, 9);
      final lastSet = started.add(const Duration(minutes: 5));
      final now = started.add(const Duration(minutes: 7));

      expect(
        LiveModesController.setElapsedSecAt(
          now,
          startedAt: started,
          lastSetAt: lastSet,
          restSec: 90,
        ),
        30,
      );
      expect(
        LiveModesController.setElapsedSecAt(
          now,
          startedAt: started,
          lastSetAt: lastSet,
          restSec: 90,
          skippedAt: now,
        ),
        0,
      );
      expect(
        LiveModesController.setElapsedSecAt(
          now,
          startedAt: started,
          lastSetAt: lastSet,
          restSec: 90,
          skippedAt: lastSet.add(const Duration(seconds: 30)),
        ),
        90,
      );
      expect(
        LiveModesController.setElapsedSecAt(
          now,
          startedAt: started,
          lastSetAt: lastSet,
          restSec: 90,
          skippedAt: lastSet.subtract(const Duration(seconds: 5)),
        ),
        30,
      );
    });
  });
}
