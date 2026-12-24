import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/utils/hr_zones.dart';
import 'package:heliolytics/data/models/hr_zones.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/data/services/workouts/workout_sources.dart';

import '../../../modules/workouts/live_distance_test_support.dart';
import '../../../support/hr_zones_support.dart';

class _MockActivities extends Mock implements ActivitiesService {}

/// A GPS source whose permission prompt stays open until the test answers it.
class _PromptPositionSource extends FakeWorkoutPositionSource {
  final prompt = Completer<bool>();

  @override
  Future<bool> hasPermission() => prompt.future;
}

/// A recorder with no seeded values and a strap the test drives.
class _LiveRig {
  _LiveRig({
    HrZonesService? hrZones,
    WorkoutPositionSource? positions,
    MockWorkoutSessionService? uploader,
  }) {
    when(() => liveHr.state).thenReturn(live);
    when(() => liveHr.startMonitoring()).thenAnswer((_) async => starts++);
    when(() => liveHr.stopMonitoring()).thenAnswer((_) async {});
    recorder = WorkoutRecorderService(
      uploader: uploader ?? acceptingUploader(),
      hrZones: hrZones ?? resolvedHrZones(),
      liveHr: liveHr,
      positionSource: positions ?? FakeWorkoutPositionSource(),
      stepSource: FakeWorkoutStepSource(),
      now: () => clock.now,
    )..onInit();
  }

  final clock = TestClock();
  final live = Rx<LiveHrState>(const LiveHrState());
  final liveHr = MockLiveHrService();
  late final WorkoutRecorderService recorder;
  int starts = 0;

  /// The strap link fails or drops, as the live service reports it.
  void drop() =>
      live.value = LiveHrState(errorMessage: 'Strap not found $starts');
}

/// A recorder that starts every workout part way through, with the values a
/// test gives.
SeededRecorder _recorder(
  TestClock clock, {
  WorkoutSeed? fixture,
  MockWorkoutSessionService? uploader,
}) => SeededRecorder(
  uploader: uploader ?? acceptingUploader(),
  hrZones: resolvedHrZones(),
  seed: fixture ?? recordingFixture(),
  now: () => clock.now,
);

void main() {
  setUpAll(() => registerFallbackValue(liveFallbackSession()));

  group('start', () {
    test('a seeded test workout keeps its start time and route', () async {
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
      expect(session.gps, hasLength(6));
      expect(recording.avgBpm, 148);
      expect(recording.kcal, 238);
      expect(
        recording.stillSince,
        clock.now.subtract(const Duration(seconds: 482)),
      );
    });

    test('it records before the profile or the prompt answer', () async {
      final read = Completer<HrZoneProfile>();
      final hrZones = resolvedHrZones();
      when(hrZones.resolve).thenAnswer((_) => read.future);
      final positions = _PromptPositionSource();
      final rig = _LiveRig(hrZones: hrZones, positions: positions);

      final starting = rig.recorder.start('run');

      expect(rig.recorder.isRunning, isTrue);
      expect(rig.recorder.session?.startedAt, rig.clock.now);
      expect(rig.recorder.current?.zones, testHrZoneProfile);
      expect(rig.starts, 1);

      const served = HrZoneProfile(maxHr: 200, source: MaxHrSource.manual);
      read.complete(served);
      positions.prompt.complete(true);
      await starting;
      await pumpEventQueue();

      expect(rig.recorder.current?.zones, served);
      expect(rig.recorder.session?.startedAt, rig.clock.now);
    });

    test('a profile that cannot be read keeps the phone zones', () async {
      final hrZones = resolvedHrZones();
      when(hrZones.resolve).thenAnswer((_) async => throw StateError('down'));
      final rig = _LiveRig(hrZones: hrZones);

      await rig.recorder.start('badminton');
      await pumpEventQueue();

      expect(rig.recorder.isRunning, isTrue);
      expect(rig.recorder.current?.zones, testHrZoneProfile);
    });

    test('starting asks for the strap heart rate', () async {
      final liveHr = MockLiveHrService();
      final live = Rx<LiveHrState>(const LiveHrState());
      when(() => liveHr.state).thenReturn(live);
      when(() => liveHr.startMonitoring()).thenAnswer((_) async {});
      when(() => liveHr.stopMonitoring()).thenAnswer((_) async {});
      final service = SeededRecorder(
        uploader: acceptingUploader(),
        hrZones: resolvedHrZones(),
        liveHr: liveHr,
        now: () => DateTime.utc(2026, 12, 11, 9),
      );

      await service.start('strength');

      verify(() => liveHr.startMonitoring()).called(1);
    });

    test('a GPS sport with outdoor off never asks for or records GPS', () async {
      final clock = TestClock();
      final positions = FakeWorkoutPositionSource();
      final steps = FakeWorkoutStepSource();
      final service = WorkoutRecorderService(
        uploader: acceptingUploader(),
        hrZones: resolvedHrZones(),
        positionSource: positions,
        stepSource: steps,
        now: () => clock.now,
      );

      final started = await service.start('run', outdoor: false);
      await pumpEventQueue();

      expect(started.outdoor, isFalse);
      expect(started.findingGps, isFalse);
      expect(positions.permissionChecks, 0);
      expect(positions.positionSubscriptions, 0);

      steps.add(0);
      await pumpEventQueue();
      clock.advance(const Duration(seconds: 30));
      steps.add(1000);
      await pumpEventQueue();

      expect(service.current?.session.steps, 1000);
      expect(service.current?.session.distanceM, 780);
      expect(service.current?.estimateDistanceM, 780);
      expect(service.current?.session.paceSecPerKm, isNotNull);
      expect(service.current?.findingGps, isFalse);
    });

    test('without location the steps distance is saved, and standing around '
        'is no pace', () async {
      final clock = TestClock();
      final steps = FakeWorkoutStepSource();
      final service = WorkoutRecorderService(
        uploader: acceptingUploader(),
        hrZones: resolvedHrZones(),
        positionSource: FakeWorkoutPositionSource(
          permissionGranted: false,
        ),
        stepSource: steps,
        now: () => clock.now,
      );

      await service.start('walk');
      await pumpEventQueue();
      expect(service.paceFor(steps: true), isNull);

      steps.add(0);
      await pumpEventQueue();
      clock.advance(const Duration(minutes: 20));
      steps.add(300);
      await pumpEventQueue();
      expect(service.distanceFor(steps: true), 234);
      expect(service.paceFor(steps: true), isNull);

      final stopped = await service.stop();
      expect(stopped?.session.distanceM, 234);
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
        positionSource: FakeWorkoutPositionSource(),
        stepSource: FakeWorkoutStepSource(),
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
        positionSource: FakeWorkoutPositionSource(),
        stepSource: FakeWorkoutStepSource(),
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

  group('strap heart rate', () {
    test('a dropout is retried after 5, 10, 20, then every 30 s', () {
      fakeAsync((async) {
        final rig = _LiveRig();
        unawaited(rig.recorder.start('badminton'));
        async.flushMicrotasks();
        verify(() => rig.liveHr.endOwnerHold()).called(1);
        rig.starts = 0;

        for (final (index, wait) in [5, 10, 20, 30, 30].indexed) {
          rig.drop();
          async.elapse(Duration(seconds: wait - 1));
          expect(rig.starts, index, reason: 'try ${index + 1} is early');
          async.elapse(const Duration(seconds: 1));
          expect(rig.starts, index + 1, reason: 'try ${index + 1}');
        }
      });
    });

    test('a reading resets the wait', () {
      fakeAsync((async) {
        final rig = _LiveRig();
        unawaited(rig.recorder.start('badminton'));
        async.flushMicrotasks();
        rig.drop();
        async.elapse(const Duration(seconds: 5));
        rig.drop();
        async.elapse(const Duration(seconds: 10));

        rig.live.value = LiveHrState(
          phase: LiveHrPhase.fresh,
          bpm: 140,
          sampledAt: rig.clock.now,
        );
        rig.starts = 0;
        rig.drop();
        async.elapse(const Duration(seconds: 5));

        expect(rig.starts, 1);
      });
    });

    test('a paused workout keeps trying, a finished one stops', () {
      fakeAsync((async) {
        final rig = _LiveRig();
        unawaited(rig.recorder.start('badminton'));
        async.flushMicrotasks();
        unawaited(rig.recorder.pause());
        async.flushMicrotasks();
        rig.starts = 0;
        rig.drop();
        async.elapse(const Duration(seconds: 5));
        expect(rig.starts, 1);

        rig.drop();
        unawaited(rig.recorder.stop());
        async.elapse(const Duration(minutes: 2));
        expect(rig.starts, 1);
      });
    });
  });

  group('stop', () {
    test('returns before the upload, and landed reports the id', () async {
      final upload = Completer<WorkoutSession>();
      final uploader = MockWorkoutSessionService();
      when(
        () => uploader.upsert(any(), any()),
      ).thenAnswer((_) => upload.future);
      final rig = _LiveRig(uploader: uploader);
      final started = await rig.recorder.start('badminton');

      final stopped = await rig.recorder.stop();

      expect(stopped?.session.state, WorkoutSessionState.finished);
      expect(rig.recorder.landed.value, isNull);
      expect(rig.recorder.notSaved.value, isFalse);

      upload.complete(stopped!.session.copyWith(id: 'act_1'));
      await pumpEventQueue();

      expect(rig.recorder.landed.value, (
        clientId: started.clientId,
        serverId: 'act_1',
      ));
    });

    test('a failed upload does not land', () async {
      final uploader = MockWorkoutSessionService();
      when(
        () => uploader.upsert(any(), any()),
      ).thenThrow(StateError('offline'));
      final rig = _LiveRig(uploader: uploader);
      await rig.recorder.start('badminton');

      await rig.recorder.stop();
      await pumpEventQueue();

      expect(rig.recorder.landed.value, isNull);
      expect(rig.recorder.notSaved.value, isTrue);
    });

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

    test('a sport without a route is never asked about', () async {
      final rig = _LiveRig();
      await rig.recorder.start('badminton');
      rig.clock.advance(const Duration(minutes: 1));
      await rig.recorder.pause();
      rig.clock.advance(const Duration(minutes: 1));
      await rig.recorder.resume();
      rig.clock.advance(const Duration(hours: 1));

      expect(rig.recorder.asksStillAt(rig.clock.now), isFalse);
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

    test('another sport ends and keeps the running workout', () async {
      final uploader = acceptingUploader();
      final rig = _LiveRig(uploader: uploader);
      final started = await rig.recorder.start('run');
      rig.clock.advance(const Duration(minutes: 20));

      final other = await rig.recorder.startOrAttach('badminton');
      await pumpEventQueue();

      expect(other.session.sportId, 'badminton');
      expect(other.clientId, isNot(started.clientId));
      expect(rig.recorder.clientId, other.clientId);
      final captured = verify(
        () => uploader.upsert(captureAny(), captureAny()),
      ).captured;
      expect(captured.first, started.clientId);
      final kept = captured[1] as WorkoutSession;
      expect(kept.state, WorkoutSessionState.finished);
      expect(kept.elapsedSec, 1200);
    });

    test('attaching during a start joins it, whatever Outdoor says', () async {
      final positions = _PromptPositionSource();
      final rig = _LiveRig(positions: positions);
      final starting = rig.recorder.start('run', outdoor: true);

      final attaching = rig.recorder.startOrAttach('run', outdoor: false);
      positions.prompt.complete(false);
      final (started, attached) = await (starting, attaching).wait;

      expect(attached.clientId, started.clientId);
      expect(attached.outdoor, isTrue);
      expect(attached.findingGps, isFalse);
      expect(rig.starts, 1);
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
      await service.pause();
      await service.resume();
      await service.stopAtStill();
      await pumpEventQueue();

      final calls = verify(
        () => uploader.upsert(captureAny(), captureAny()),
      ).captured;
      final ids = calls.whereType<String>().toList();
      final sessions = calls.whereType<WorkoutSession>().toList();
      expect(ids, everyElement(started.clientId));
      expect(ids, hasLength(3));
      expect(sessions.map((session) => session.state), [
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
      await pumpEventQueue();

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

    test('a successful end upload marks the workout day changed', () async {
      final clock = TestClock();
      final activities = _MockActivities();
      final service = WorkoutRecorderService(
        uploader: acceptingUploader(),
        hrZones: resolvedHrZones(),
        positionSource: FakeWorkoutPositionSource(),
        stepSource: FakeWorkoutStepSource(),
        activities: activities,
        now: () => clock.now,
      );
      await service.start('run');

      await service.stop();
      await pumpEventQueue();

      verify(() => activities.markChanged('2026-12-11')).called(1);
    });

    test('a retry upload marks the day changed only once it lands', () async {
      final clock = TestClock();
      final activities = _MockActivities();
      var failures = 1;
      final uploader = MockWorkoutSessionService();
      when(() => uploader.upsert(any(), any())).thenAnswer((invocation) async {
        if (failures-- > 0) throw StateError('upload unavailable');
        return invocation.positionalArguments[1] as WorkoutSession;
      });
      final service = WorkoutRecorderService(
        uploader: uploader,
        hrZones: resolvedHrZones(),
        positionSource: FakeWorkoutPositionSource(),
        stepSource: FakeWorkoutStepSource(),
        activities: activities,
        now: () => clock.now,
      );
      await service.start('run');

      await service.stop();
      await pumpEventQueue();
      verifyNever(() => activities.markChanged(any()));

      await service.retryUpload();

      verify(() => activities.markChanged('2026-12-11')).called(1);
    });
  });
}
