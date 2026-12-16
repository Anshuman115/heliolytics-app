import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/utils/hr_zones.dart';
import 'package:heliolytics/app/data/models/hr_zones.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';

import '../../../modules/workouts/live_distance_test_support.dart';
import '../../../../support/hr_zones_support.dart';
import '../../../../support/memory_asset_bundle.dart';

/// A recorder that starts every workout from the capability fixture.
SeededRecorder _recorder(
  TestClock clock, {
  String? fixture,
  MockWorkoutSessionService? uploader,
}) => SeededRecorder(
  uploader: uploader ?? acceptingUploader(),
  hrZones: resolvedHrZones(),
  fixtures: FixtureStore(
    bundle: fixture == null
        ? bundledCapability()
        : MemoryAssetBundle({liveCapabilityAsset: fixture}),
  ),
  now: () => clock.now,
);

void main() {
  setUpAll(() => registerFallbackValue(liveFallbackSession()));

  group('start', () {
    test('seeds the workout from the capability fixture', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      final recording = await service.start('run');
      final session = recording.session;

      expect(session.sportId, 'run');
      expect(session.sportFamily, WorkoutSportFamily.distance);
      expect(session.state, WorkoutSessionState.recording);
      expect(
        session.startedAt,
        clock.now.subtract(const Duration(seconds: 1476)),
      );
      expect(session.elapsedSec, 1476);
      expect(session.distanceM, 4320);
      expect(session.paceSecPerKm, 342);
      expect(session.steps, 3020);
      expect(recording.gpsAccuracyM, 4);
      expect(recording.findingGps, isFalse);
      expect(recording.avgPaceSecPerKm, 341);
      expect(recording.avgBpm, 148);
      expect(recording.kcal, 238);
      expect(recording.estimateDistanceM, 4300);
      expect(recording.estimatePaceSecPerKm, 350);
      expect(recording.autoPauseAfter, const Duration(seconds: 480));
      expect(
        recording.stillSince,
        clock.now.subtract(const Duration(seconds: 482)),
      );
    });

    test('seeds the completed laps from their lengths', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      final session = (await service.start('run')).session;

      expect(session.laps.map((lap) => lap.n), [1, 2, 3]);
      expect(session.laps.map((lap) => lap.at), [
        clock.now.subtract(const Duration(seconds: 994)),
        clock.now.subtract(const Duration(seconds: 523)),
        clock.now.subtract(const Duration(seconds: 60)),
      ]);
    });

    test('seeds the route from the track points', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      final session = (await service.start('run')).session;

      expect(session.gps, hasLength(6));
      expect(session.gps.first.at, session.startedAt);
      expect(session.gps.first.lat, 12.9710);
      expect(session.gps.first.lng, 77.5940);
      expect(session.gps.first.accM, 4);
      expect(
        session.gps.last.at,
        session.startedAt.add(const Duration(seconds: 1470)),
      );
    });

    test('finding a fix hides distance, steps and the route', () async {
      final clock = TestClock();
      final service = _recorder(
        clock,
        fixture: recordingFixture(finding: true),
      );
      final recording = await service.start('run');
      final session = recording.session;

      expect(recording.findingGps, isTrue);
      expect(recording.gpsAccuracyM, isNull);
      expect(recording.stillSince, isNull);
      expect(recording.avgPaceSecPerKm, isNull);
      expect(recording.avgBpm, 141);
      expect(recording.kcal, isNull);
      expect(session.elapsedSec, 42);
      expect(
        session.startedAt,
        clock.now.subtract(const Duration(seconds: 42)),
      );
      expect(session.distanceM, isNull);
      expect(session.paceSecPerKm, isNull);
      expect(session.steps, isNull);
      expect(session.laps, isEmpty);
      expect(session.gps, isEmpty);
    });

    test('seeds the mode values from the capability fixture', () async {
      final clock = TestClock();
      final recording = await _recorder(clock).start('strength');
      final session = recording.session;
      final startedAt = clock.now.subtract(const Duration(seconds: 1476));

      expect(session.sportFamily, WorkoutSportFamily.strength);
      expect(recording.startBpm, 76);
      expect(recording.peakBpm, 176);
      expect(recording.zoneMinutes, [1, 3, 12, 7, 2]);
      expect(recording.exercise, 'Bench press');
      expect(session.effort, 3);
      expect(session.peakHrByRound.map((peak) => peak.bpm), [
        162,
        168,
        172,
        176,
      ]);
      expect(session.events.map((event) => event.type), [
        WorkoutEventType.rep,
        WorkoutEventType.rep,
        WorkoutEventType.set,
        WorkoutEventType.set,
        WorkoutEventType.round,
        WorkoutEventType.round,
        WorkoutEventType.round,
        WorkoutEventType.round,
        WorkoutEventType.period,
      ]);

      final set = session.events[2];
      expect(set.n, 1);
      expect(set.reps, 10);
      expect(set.kg, 60);
      expect(set.durationSec, 48);
      expect(set.at, startedAt.add(const Duration(seconds: 48)));
    });

    test('leaves out a mark the session has not reached yet', () async {
      final clock = TestClock();
      final recording = await _recorder(
        clock,
        fixture: recordingFixture(finding: true),
      ).start('run');

      expect(recording.session.events.map((event) => event.type), [
        WorkoutEventType.period,
      ]);
    });

    test('throws when the capability fixture is missing', () async {
      final service = WorkoutRecorderService(
        uploader: acceptingUploader(),
        hrZones: resolvedHrZones(),
        fixtures: FixtureStore(bundle: MemoryAssetBundle({})),
        now: () => DateTime.utc(2026, 12, 11, 9),
      );

      await expectLater(service.start('run'), throwsA(anything));
    });
  });

  group('zones', () {
    test('a workout keeps the maximum and starts it began with', () async {
      final clock = TestClock();
      final provider = resolvedHrZones(
        const HrZoneProfile(
          maxHr: 185,
          source: MaxHrSource.manual,
          revision: 3,
          fromServer: true,
        ),
      );
      final service = WorkoutRecorderService(
        uploader: acceptingUploader(),
        hrZones: provider,
        fixtures: FixtureStore(bundle: bundledCapability()),
        now: () => clock.now,
      );

      final started = await service.start('run');
      when(provider.resolve).thenAnswer(
        (_) async => const HrZoneProfile(
          maxHr: 200,
          source: MaxHrSource.manual,
          revision: 4,
          fromServer: true,
        ),
      );
      await service.lap();
      await service.pause();
      await service.resume();

      expect(started.zones.maxHr, 185);
      expect(service.current?.zones.maxHr, 185);
      expect(service.current?.zones.revision, 3);
      verify(provider.resolve).called(1);
    });

    test('the next workout takes the changed profile', () async {
      final clock = TestClock();
      final provider = resolvedHrZones();
      final service = WorkoutRecorderService(
        uploader: acceptingUploader(),
        hrZones: provider,
        fixtures: FixtureStore(bundle: bundledCapability()),
        now: () => clock.now,
      );
      await service.start('run');
      await service.stop();
      when(provider.resolve).thenAnswer(
        (_) async =>
            const HrZoneProfile(maxHr: 200, source: MaxHrSource.manual),
      );

      final next = await service.start('run');

      expect(next.zones.maxHr, 200);
    });
  });

  group('pause and resume', () {
    test('pause freezes elapsed time until resume', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      await service.start('run');

      clock.advance(const Duration(seconds: 60));
      final paused = await service.pause();
      expect(paused?.session.state, WorkoutSessionState.paused);
      expect(paused?.session.elapsedSec, 1536);
      expect(paused?.session.pauses, hasLength(1));
      expect(paused?.session.pauses.single.endedAt, isNull);

      clock.advance(const Duration(seconds: 84));
      final resumed = await service.resume();
      expect(resumed?.session.state, WorkoutSessionState.recording);
      expect(resumed?.session.elapsedSec, 1536);
      expect(resumed?.session.pauses.single.endedAt, clock.now);

      clock.advance(const Duration(seconds: 60));
      final pausedAgain = await service.pause();
      expect(pausedAgain?.session.elapsedSec, 1596);
      expect(pausedAgain?.session.pauses, hasLength(2));
    });

    test('a pause is ignored when the workout is not running', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      await service.start('run');
      clock.advance(const Duration(seconds: 60));
      await service.pause();

      clock.advance(const Duration(seconds: 10));
      final paused = await service.pause();
      expect(paused?.session.pauses, hasLength(1));
    });
  });

  group('lap', () {
    test('marks a lap at the current distance and time', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      await service.start('run');
      clock.advance(const Duration(seconds: 120));

      final marked = await service.lap();
      final laps = marked!.session.laps;

      expect(laps, hasLength(4));
      expect(laps.last.n, 4);
      expect(laps.last.at, clock.now);
      expect(laps.last.distanceM, 4320);
      expect(marked.session.elapsedSec, 1596);
    });

    test('a lap is ignored while paused', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      await service.start('run');
      await service.pause();
      clock.advance(const Duration(seconds: 10));

      final lap = await service.lap();
      expect(lap?.session.laps, hasLength(3));
    });
  });

  group('plan and marks', () {
    test('sets the plan the session follows', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      await service.start('strength');

      final recording = await service.setPlan(
        const WorkoutSessionPlan(sets: 4, restSec: 90, exercise: 'Bench press'),
      );
      final session = recording!.session;

      expect(session.plan?.sets, 4);
      expect(session.plan?.restSec, 90);
      expect(session.plan?.exercise, 'Bench press');
      expect(session.elapsedSec, 1476);
      expect(session.state, WorkoutSessionState.recording);
    });

    test('a plan before start is not kept', () async {
      final service = _recorder(TestClock());
      expect(await service.setPlan(const WorkoutSessionPlan(sets: 3)), isNull);
    });

    test('numbers marks of each kind separately', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      await service.start('strength');

      await service.mark(WorkoutEventType.rep, at: clock.now);
      final recording = await service.mark(
        WorkoutEventType.round,
        at: clock.now,
      );
      final session = recording!.session;

      List<int> numbers(WorkoutEventType type) => [
        for (final event in session.events)
          if (event.type == type) event.n,
      ];
      expect(numbers(WorkoutEventType.rep), [1, 2, 3]);
      expect(numbers(WorkoutEventType.round), [1, 2, 3, 4, 5]);
      expect(numbers(WorkoutEventType.set), [1, 2]);
      expect(session.events.last.n, 5);
      expect(session.events.last.at, clock.now);
    });

    test('records a set with its reps, weight and length', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      await service.start('strength');

      final recording = await service.mark(
        WorkoutEventType.set,
        reps: 12,
        kg: 62,
        durationSec: 40,
        at: clock.now,
      );
      final set = recording!.session.events.last;

      expect(set.n, 3);
      expect(set.reps, 12);
      expect(set.kg, 62);
      expect(set.durationSec, 40);
      expect(set.at, clock.now);
    });

    test('a mark while paused is not recorded', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      await service.start('strength');
      await service.pause();
      final before = service.session!.events.length;

      await service.mark(WorkoutEventType.rep, at: clock.now);

      expect(service.session!.events, hasLength(before));
    });
  });

  group('stop', () {
    test('ends the workout now', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      await service.start('run');
      clock.advance(const Duration(seconds: 30));

      final stopped = await service.stop();
      expect(stopped?.session.state, WorkoutSessionState.finished);
      expect(stopped?.session.endedAt, clock.now);
      expect(stopped?.session.elapsedSec, 1506);

      final again = await service.stop();
      expect(again?.session.endedAt, clock.now);
    });

    test('ends at an explicit time', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      await service.start('run');
      clock.advance(const Duration(seconds: 60));
      final stillSince = service.current?.stillSince;

      final stopped = await service.stop(at: stillSince);
      expect(stopped?.session.endedAt, stillSince);
      expect(stopped?.session.elapsedSec, 994);
      expect(stopped?.session.state, WorkoutSessionState.finished);
    });

    test('ends now and closes the open pause', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      await service.start('run');
      clock.advance(const Duration(seconds: 60));
      await service.pause();
      clock.advance(const Duration(seconds: 10));

      final stopped = await service.stop();
      expect(stopped?.session.endedAt, clock.now);
      expect(stopped?.session.pauses.single.endedAt, clock.now);
      expect(stopped?.session.elapsedSec, 1536);
    });
  });

  group('live clock and still question', () {
    test('elapsed at a time follows the clock and excludes pauses', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      await service.start('run');
      clock.advance(const Duration(seconds: 30));
      expect(service.elapsedSecAt(clock.now), 1506);

      await service.pause();
      clock.advance(const Duration(seconds: 10));
      expect(service.elapsedSecAt(clock.now), 1506);

      await service.resume();
      clock.advance(const Duration(seconds: 5));
      expect(service.elapsedSecAt(clock.now), 1511);
    });

    test('no recording has no elapsed time', () {
      final service = _recorder(TestClock());
      expect(service.elapsedSecAt(DateTime.utc(2026)), 0);
    });

    test('the still question waits for the still window', () async {
      final clock = TestClock();
      final service = _recorder(
        clock,
        fixture: recordingFixture(stillSinceSec: 300),
      );
      await service.start('run');
      expect(service.asksStillAt(clock.now), isFalse);

      clock.advance(const Duration(seconds: 181));
      expect(service.asksStillAt(clock.now), isTrue);
    });

    test('a paused workout is not asked about', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      await service.start('run');
      await service.pause();

      expect(service.asksStillAt(clock.now), isFalse);
    });

    test('dismissing the question keeps the workout going', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      await service.start('run');
      expect(service.asksStillAt(clock.now), isTrue);

      service.dismissStill();
      expect(service.stillDismissed.value, isTrue);
      expect(service.asksStillAt(clock.now), isFalse);

      await service.start('run');
      expect(service.stillDismissed.value, isFalse);
      expect(service.asksStillAt(clock.now), isTrue);
    });

    test('end at still stops where movement stopped', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      await service.start('run');
      clock.advance(const Duration(seconds: 60));
      final stillSince = service.current?.stillSince;

      final stopped = await service.stopAtStill();

      expect(stopped?.session.endedAt, stillSince);
      expect(stopped?.session.elapsedSec, 994);
      expect(stopped?.session.state, WorkoutSessionState.finished);
    });
  });

  group('ordering', () {
    test('a second pause before the first lands is ignored', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      await service.start('run');

      final first = service.pause();
      final second = service.pause();
      await Future.wait<WorkoutRecording?>([first, second]);

      expect(service.session!.state, WorkoutSessionState.paused);
      expect(service.session!.pauses, hasLength(1));
    });

    test('end at still after a pause still ends the workout', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      await service.start('run');

      final pausing = service.pause();
      clock.advance(const Duration(seconds: 5));
      final stopping = service.stopAtStill();
      await Future.wait<WorkoutRecording?>([pausing, stopping]);

      expect(service.session!.state, WorkoutSessionState.finished);
      expect(service.session!.pauses.single.endedAt, isNotNull);
    });

    test('a second end at still keeps the first', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      await service.start('run');
      clock.advance(const Duration(seconds: 60));

      final first = await service.stopAtStill();
      final second = await service.stopAtStill();

      expect(second?.session.endedAt, first?.session.endedAt);
      expect(second?.session.elapsedSec, first?.session.elapsedSec);
    });
  });

  group('one workout identity', () {
    test('start or attach keeps the running workout', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      final started = await service.start('run');

      final attached = await service.startOrAttach('run');

      expect(attached.session.startedAt, started.session.startedAt);
      expect(service.clientId, started.clientId);
      expect(service.recording.value, same(attached));
    });

    test('start or attach starts another sport', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      final started = await service.start('run');
      clock.advance(const Duration(seconds: 1));

      final other = await service.startOrAttach('strength');

      expect(other.session.sportId, 'strength');
      expect(other.clientId, isNot(started.clientId));
    });

    test('start or attach starts again after a finished workout', () async {
      final clock = TestClock();
      final service = _recorder(clock);
      final started = await service.start('run');
      await service.stop();
      clock.advance(const Duration(seconds: 1));

      final again = await service.startOrAttach('run');

      expect(again.session.state, WorkoutSessionState.recording);
      expect(again.clientId, isNot(started.clientId));
    });
  });

  group('upload path', () {
    test('every state change reaches the server with one client id', () async {
      final clock = TestClock();
      final uploader = acceptingUploader();
      final service = _recorder(clock, uploader: uploader);
      final started = await service.start('run');

      clock.advance(const Duration(seconds: 30));
      await service.lap();
      await service.pause();
      await service.resume();
      await service.stopAtStill();

      final calls = verify(
        () => uploader.upsert(captureAny(), captureAny()),
      ).captured;
      final ids = calls.whereType<String>().toList();
      final sessions = calls.whereType<WorkoutSession>().toList();
      expect(ids, everyElement(started.clientId));
      expect(ids, hasLength(4));
      expect(sessions.map((session) => session.state), [
        WorkoutSessionState.recording,
        WorkoutSessionState.paused,
        WorkoutSessionState.recording,
        WorkoutSessionState.finished,
      ]);
    });

    test('a failed end is kept for a retry with the same id', () async {
      final clock = TestClock();
      final uploader = acceptingUploader();
      final service = _recorder(clock, uploader: uploader);
      final started = await service.start('run');
      clearInteractions(uploader);
      when(
        () => uploader.upsert(any(), any()),
      ).thenThrow(StateError('upload unavailable'));

      await service.stopAtStill();

      expect(service.notSaved.value, isTrue);
      expect(service.session?.state, WorkoutSessionState.finished);

      final ids = <String>[];
      when(() => uploader.upsert(captureAny(), any())).thenAnswer((
        invocation,
      ) async {
        ids.add(invocation.positionalArguments[0] as String);
        return invocation.positionalArguments[1] as WorkoutSession;
      });
      await service.retryUpload();

      expect(service.notSaved.value, isFalse);
      expect(ids, [started.clientId]);
    });

    test('two quick pushes upload in call order', () async {
      final clock = TestClock();
      final uploader = acceptingUploader();
      final service = _recorder(clock, uploader: uploader);
      await service.start('run');
      final first = Completer<WorkoutSession>();
      final second = Completer<WorkoutSession>();
      var calls = 0;
      when(() => uploader.upsert(any(), any())).thenAnswer((_) {
        calls++;
        return calls == 1 ? first.future : second.future;
      });

      final one = service.push();
      final two = service.push();
      await Future<void>.delayed(Duration.zero);

      expect(calls, 1);

      first.complete(service.session!);
      await Future<void>.delayed(Duration.zero);

      expect(calls, 2);

      second.complete(service.session!);
      await Future.wait<void>([one, two]);
    });
  });
}
