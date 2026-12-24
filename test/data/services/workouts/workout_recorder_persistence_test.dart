import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/utils/hr_zones.dart';
import 'package:heliolytics/data/models/hr_zones.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/data/services/workouts/workout_track_math.dart';
import 'package:heliolytics/data/services/workouts/workout_session_storage.dart';

import '../../../support/hr_zones_support.dart';
import '../../../modules/workouts/live_distance_test_support.dart';

const String _strength = 'strength';

class _MockActivities extends Mock implements ActivitiesService {}

/// A recorder over the shared box, a strap stream and a clock the test moves.
class _Rig {
  _Rig(
    this.box, {
    this.clock,
    HrZoneProfile? zones,
    MockWorkoutSessionService? uploader,
    ConnectivityState? connectivity,
    FakeWorkoutPositionSource? positionSource,
    FakeWorkoutStepSource? stepSource,
    this.activities,
    Future<void> Function(bool)? keepRunning,
  }) : uploader = uploader ?? _recordingUploader(),
       live = Rx<LiveHrState>(const LiveHrState()),
       liveHr = MockLiveHrService() {
    when(() => liveHr.state).thenReturn(live);
    when(() => liveHr.startMonitoring()).thenAnswer((_) async {});
    when(() => liveHr.stopMonitoring()).thenAnswer((_) async {});
    recorder = WorkoutRecorderService(
      uploader: this.uploader,
      hrZones: resolvedHrZones(zones ?? testHrZoneProfile),
      storage: WorkoutSessionStorage(box: box),
      liveHr: liveHr,
      connectivity: connectivity,
      positionSource: positionSource ?? FakeWorkoutPositionSource(),
      stepSource: stepSource ?? FakeWorkoutStepSource(),
      activities: activities,
      keepRunning: keepRunning,
      now: () => clock!.now,
    )..onInit();
  }

  final Box<String> box;
  final TestClock? clock;
  final MockWorkoutSessionService uploader;
  final MockLiveHrService liveHr;
  final Rx<LiveHrState> live;
  final ActivitiesService? activities;
  late final WorkoutRecorderService recorder;

  /// The strap reports [bpm] at the clock's time.
  void strap(int bpm) {
    live.value = LiveHrState(
      phase: LiveHrPhase.fresh,
      bpm: bpm,
      sampledAt: clock!.now,
    );
  }

  /// One reading a second for [seconds] seconds at [bpm].
  Future<void> beat(int seconds, int bpm) async {
    for (var i = 0; i < seconds; i++) {
      await recorder.recordHrSample(clock!.now, bpm);
      clock!.advance(const Duration(seconds: 1));
    }
  }
}

MockWorkoutSessionService _recordingUploader() {
  final uploader = MockWorkoutSessionService();
  when(() => uploader.upsert(any(), any())).thenAnswer(
    (invocation) async => invocation.positionalArguments[1] as WorkoutSession,
  );
  return uploader;
}

WorkoutPosition _fix(DateTime at, {double lat = 12}) =>
    WorkoutPosition(at: at, lat: lat, lng: 77, accuracyM: 5);

void main() {
  late Directory directory;
  late Box<String> box;

  setUpAll(() => registerFallbackValue(liveFallbackSession()));

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('heliolytics-recorder-');
    Hive.init(directory.path);
    box = await Hive.openBox<String>('workout_session_test_box');
  });

  tearDown(() async {
    await box.close();
    await directory.delete(recursive: true);
  });

  group('start', () {
    test('a sport without GPS reads no fixture and starts empty', () async {
      final clock = TestClock();
      final rig = _Rig(box, clock: clock);

      final recording = await rig.recorder.start(_strength);
      final session = recording.session;

      expect(session.startedAt, clock.now);
      expect(session.elapsedSec, 0);
      expect(session.gps, isEmpty);
      expect(session.hrSamples, isEmpty);
      expect(recording.peakBpm, isNull);
      expect(recording.avgBpm, isNull);
      expect(recording.kcal, isNull);
      expect(recording.zoneMinutes, [0, 0, 0, 0, 0]);
      expect(recording.stillSince, isNull);
    });

    test('a GPS sport starts finding a fix with no numbers yet', () async {
      final rig = _Rig(box, clock: TestClock());

      final recording = await rig.recorder.start('run');

      expect(recording.findingGps, isTrue);
      expect(recording.session.distanceM, isNull);
      expect(recording.session.gps, isEmpty);
      expect(recording.avgBpm, isNull);
      expect(recording.peakBpm, isNull);
      expect(recording.kcal, isNull);
      expect(recording.zoneMinutes, [0, 0, 0, 0, 0]);
    });

    test('starting asks for the strap heart rate', () async {
      final rig = _Rig(box, clock: TestClock());

      await rig.recorder.start(_strength);

      verify(() => rig.liveHr.startMonitoring()).called(1);
    });
  });

  group('heart-rate readings', () {
    test(
      'one valid reading a second is kept, with the figures from them',
      () async {
        final clock = TestClock();
        final rig = _Rig(box, clock: clock);
        await rig.recorder.start(_strength);

        await rig.beat(10, 100);
        await rig.beat(10, 150);

        final recording = rig.recorder.current!;
        expect(recording.session.hrSamples, hasLength(20));
        expect(recording.peakBpm, 150);
        expect(recording.avgBpm, 125);
      },
    );

    test('a second reading in the same second is dropped', () async {
      final clock = TestClock();
      final rig = _Rig(box, clock: clock);
      await rig.recorder.start(_strength);

      await rig.recorder.recordHrSample(clock.now, 120);
      await rig.recorder.recordHrSample(
        clock.now.add(const Duration(milliseconds: 600)),
        130,
      );
      await rig.recorder.recordHrSample(
        clock.now.subtract(const Duration(seconds: 3)),
        140,
      );

      expect(rig.recorder.current!.session.hrSamples.map((s) => s.hr), [120]);
    });

    test('a reading outside 30 to 230 bpm is dropped', () async {
      final clock = TestClock();
      final rig = _Rig(box, clock: clock);
      await rig.recorder.start(_strength);

      for (final bpm in [0, 29, 231, 400]) {
        await rig.recorder.recordHrSample(clock.now, bpm);
        clock.advance(const Duration(seconds: 1));
      }
      await rig.recorder.recordHrSample(clock.now, 30);
      clock.advance(const Duration(seconds: 1));
      await rig.recorder.recordHrSample(clock.now, 230);

      expect(rig.recorder.current!.session.hrSamples.map((s) => s.hr), [
        30,
        230,
      ]);
    });

    test('a paused workout takes no reading, a resumed one does', () async {
      final clock = TestClock();
      final rig = _Rig(box, clock: clock);
      await rig.recorder.start(_strength);
      await rig.beat(60, 140);

      await rig.recorder.pause();
      await rig.beat(60, 140);
      await rig.recorder.resume();
      await rig.beat(60, 140);

      final session = rig.recorder.current!.session;
      expect(session.hrSamples, hasLength(120));
      expect(
        session.hrSamples.any(
          (sample) =>
              !sample.at.isBefore(session.pauses.single.startedAt) &&
              sample.at.isBefore(session.pauses.single.endedAt!),
        ),
        isFalse,
      );
      expect(rig.recorder.current!.zoneMinutes, [0, 0, 2, 0, 0]);
    });

    test('a finished workout takes no reading', () async {
      final clock = TestClock();
      final rig = _Rig(box, clock: clock);
      await rig.recorder.start(_strength);
      await rig.beat(5, 150);
      await rig.recorder.stop();

      await rig.beat(5, 150);

      expect(rig.recorder.current!.session.hrSamples, hasLength(5));
    });

    test(
      'a live strap sample reaches the workout, a stale one does not',
      () async {
        final clock = TestClock();
        final rig = _Rig(box, clock: clock);
        await rig.recorder.start(_strength);

        rig.strap(140);
        clock.advance(const Duration(seconds: 1));
        rig.live.value = LiveHrState(
          phase: LiveHrPhase.stale,
          bpm: 140,
          sampledAt: clock.now,
        );
        clock.advance(const Duration(seconds: 1));
        rig.strap(142);
        await pumpEventQueue();

        expect(rig.recorder.current!.session.hrSamples.map((s) => s.hr), [
          140,
          142,
        ]);
      },
    );

    test(
      'the strap run is started again when something else stops it',
      () async {
        final rig = _Rig(box, clock: TestClock());
        await rig.recorder.start(_strength);
        clearInteractions(rig.liveHr);

        rig.live.value = const LiveHrState();

        verify(() => rig.liveHr.startMonitoring()).called(1);
      },
    );

    test('a failed strap start is not retried at once', () async {
      final rig = _Rig(box, clock: TestClock());
      await rig.recorder.start(_strength);
      clearInteractions(rig.liveHr);

      rig.live.value = const LiveHrState(errorMessage: 'Strap not found');

      verifyNever(() => rig.liveHr.startMonitoring());
    });

    test('stopping releases the strap run', () async {
      final rig = _Rig(box, clock: TestClock());
      await rig.recorder.start(_strength);

      await rig.recorder.stop();

      verify(() => rig.liveHr.stopMonitoring()).called(1);
    });
  });

  group('restore after the app is killed', () {
    test(
      'the session returns with its readings, pauses and zones',
      () async {
        final clock = TestClock();
        final first = _Rig(
          box,
          clock: clock,
          zones: const HrZoneProfile(
            maxHr: 186,
            source: MaxHrSource.manual,
            zoneStartsPct: [55, 65, 75, 85, 95],
            revision: 3,
            fromServer: true,
          ),
        );
        await first.recorder.start(_strength);
        await first.beat(30, 140);
        await first.recorder.pause();
        clock.advance(const Duration(seconds: 20));
        await first.recorder.resume();
        await first.beat(30, 150);
        final before = first.recorder.current!;
        await pumpEventQueue();

        // The process dies; a new one opens the same box with a changed profile.
        final second = _Rig(
          box,
          clock: clock,
          zones: const HrZoneProfile(maxHr: 200, source: MaxHrSource.manual),
        );
        await second.recorder.restore();

        final restored = second.recorder.current!;
        expect(restored.clientId, before.clientId);
        expect(restored.session.sportId, _strength);
        expect(restored.session.state, WorkoutSessionState.recording);
        expect(restored.session.hrSamples, hasLength(60));
        expect(
          restored.session.hrSamples.map((s) => (s.at, s.hr)),
          before.session.hrSamples.map((s) => (s.at, s.hr)),
        );
        expect(restored.session.pauses, hasLength(1));
        expect(restored.session.pauses.single.endedAt, isNotNull);
        expect(restored.zones.maxHr, 186);
        expect(restored.zones.zoneStartsPct, [55, 65, 75, 85, 95]);
        expect(restored.zones.revision, 3);
        expect(restored.peakBpm, 150);
        expect(restored.avgBpm, 145);
        expect(restored.zoneMinutes, before.zoneMinutes);
      },
    );

    test('a restored workout keeps taking readings', () async {
      final clock = TestClock();
      final first = _Rig(box, clock: clock);
      await first.recorder.start(_strength);
      await first.beat(5, 140);
      await pumpEventQueue();

      final second = _Rig(box, clock: clock);
      await second.recorder.restore();
      await second.beat(5, 150);

      expect(second.recorder.current!.session.hrSamples, hasLength(10));
      verify(() => second.liveHr.startMonitoring()).called(greaterThan(0));
    });

    test('readings past one chunk all come back', () async {
      final clock = TestClock();
      final first = _Rig(box, clock: clock);
      await first.recorder.start(_strength);
      await first.beat(WorkoutSessionStorage.chunkSize + 50, 140);
      await pumpEventQueue();

      final second = _Rig(box, clock: clock);
      await second.recorder.restore();

      expect(
        second.recorder.current!.session.hrSamples,
        hasLength(WorkoutSessionStorage.chunkSize + 50),
      );
    });

    test('a finished workout is not restored as running', () async {
      final clock = TestClock();
      final uploader = _recordingUploader();
      final first = _Rig(box, clock: clock, uploader: uploader);
      await first.recorder.start(_strength);
      await first.recorder.stop();
      await pumpEventQueue();

      final second = _Rig(box, clock: clock);
      await second.recorder.restore();

      expect(second.recorder.current, isNull);
    });

    test('a record that cannot be read is dropped', () async {
      await box.put('active', 'w_1');
      await box.put('meta:w_1', '{"session": 1}');
      final rig = _Rig(box, clock: TestClock());

      await rig.recorder.restore();

      expect(rig.recorder.current, isNull);
      expect(box.get('meta:w_1'), isNull);
      expect(box.get('active'), isNull);
    });
  });

  group('upload', () {
    test('a lost reply retries the same client id until it lands', () async {
      final clock = TestClock();
      var failures = 2;
      final uploader = MockWorkoutSessionService();
      when(() => uploader.upsert(any(), any())).thenAnswer((invocation) async {
        if (failures-- > 0) throw StateError('reply lost');
        return invocation.positionalArguments[1] as WorkoutSession;
      });
      final rig = _Rig(box, clock: clock, uploader: uploader);
      final started = await rig.recorder.start(_strength);
      await rig.beat(5, 140);

      await rig.recorder.pause();
      await pumpEventQueue();
      expect(rig.recorder.notSaved.value, isTrue);
      await rig.recorder.retryUpload();
      expect(rig.recorder.notSaved.value, isTrue);
      await rig.recorder.retryUpload();

      expect(rig.recorder.notSaved.value, isFalse);
      final ids = verify(
        () => uploader.upsert(captureAny(), any()),
      ).captured.cast<String>();
      expect(ids, hasLength(3));
      expect(ids.toSet(), {started.clientId});
    });

    test('the upload carries the readings as samples', () async {
      final clock = TestClock();
      final rig = _Rig(box, clock: clock);
      await rig.recorder.start(_strength);
      await rig.beat(3, 140);

      await rig.recorder.pause();
      await pumpEventQueue();

      final session = verify(
        () => rig.uploader.upsert(any(), captureAny()),
      ).captured.cast<WorkoutSession>().last;
      final body = session.toRequestJson('w_1');
      expect(body['samples'], hasLength(3));
      expect((body['samples'] as List).first, containsPair('hr', 140));
      expect((body['samples'] as List).first, isNot(contains('lat')));
    });

    test('the server id from the reply is kept', () async {
      final clock = TestClock();
      final uploader = MockWorkoutSessionService();
      when(() => uploader.upsert(any(), any())).thenAnswer(
        (invocation) async => WorkoutSession(
          id: 'act_77',
          sportId: _strength,
          state: WorkoutSessionState.recording,
          startedAt: clock.now,
        ),
      );
      final rig = _Rig(box, clock: clock, uploader: uploader);
      await rig.recorder.start(_strength);

      await rig.recorder.pause();
      await pumpEventQueue();

      expect(rig.recorder.session?.id, 'act_77');
      await pumpEventQueue();
      final restored = _Rig(box, clock: clock);
      await restored.recorder.restore();
      expect(restored.recorder.session?.id, 'act_77');
    });

    test('a finished workout that landed is no longer kept', () async {
      final clock = TestClock();
      final rig = _Rig(box, clock: clock);
      final started = await rig.recorder.start(_strength);

      await rig.recorder.stop();
      await pumpEventQueue();

      expect(box.get('meta:${started.clientId}'), isNull);
      expect(box.get('active'), isNull);
    });

    test(
      'a finished workout the server missed is sent after a restart',
      () async {
        final clock = TestClock();
        final failing = MockWorkoutSessionService();
        when(
          () => failing.upsert(any(), any()),
        ).thenThrow(StateError('offline'));
        final first = _Rig(box, clock: clock, uploader: failing);
        final started = await first.recorder.start(_strength);
        await first.beat(5, 140);
        await first.recorder.stop();
        await pumpEventQueue();
        expect(first.recorder.notSaved.value, isTrue);

        final uploader = _recordingUploader();
        final second = _Rig(box, clock: clock, uploader: uploader);
        await second.recorder.restore();

        final captured = verify(
          () => uploader.upsert(captureAny(), captureAny()),
        ).captured;
        expect(captured.first, started.clientId);
        final sent = captured.last as WorkoutSession;
        expect(sent.state, WorkoutSessionState.finished);
        expect(sent.hrSamples, hasLength(5));
        expect(box.get('meta:${started.clientId}'), isNull);
      },
    );

    test(
      'older unsent workouts go out oldest first, then the running one',
      () async {
        final clock = TestClock();
        final failing = MockWorkoutSessionService();
        when(
          () => failing.upsert(any(), any()),
        ).thenThrow(StateError('offline'));
        final first = _Rig(box, clock: clock, uploader: failing);
        final one = await first.recorder.start(_strength);
        await first.recorder.stop();
        clock.advance(const Duration(hours: 1));
        final two = await first.recorder.start(_strength);
        await first.recorder.stop();
        clock.advance(const Duration(hours: 1));
        final three = await first.recorder.start(_strength);
        await pumpEventQueue();

        final uploader = _recordingUploader();
        final second = _Rig(box, clock: clock, uploader: uploader);
        await second.recorder.restore();

        final ids = verify(
          () => uploader.upsert(captureAny(), any()),
        ).captured.cast<String>();
        expect(ids, [one.clientId, two.clientId, three.clientId]);
      },
    );

    test('reaching the server again sends what is waiting', () async {
      final clock = TestClock();
      final connectivity = ConnectivityState();
      var offline = true;
      final uploader = MockWorkoutSessionService();
      when(() => uploader.upsert(any(), any())).thenAnswer((invocation) async {
        if (offline) throw StateError('offline');
        return invocation.positionalArguments[1] as WorkoutSession;
      });
      final rig = _Rig(
        box,
        clock: clock,
        uploader: uploader,
        connectivity: connectivity,
      );
      await rig.recorder.start(_strength);
      await rig.recorder.pause();
      await pumpEventQueue();
      expect(rig.recorder.notSaved.value, isTrue);

      offline = false;
      connectivity.markSavedCopy(clock.now);
      connectivity.markNetworkReply();
      await pumpEventQueue();

      expect(rig.recorder.notSaved.value, isFalse);
    });

    test('a connection and a server reply together upload once', () async {
      final clock = TestClock();
      final changes = StreamController<List<ConnectivityResult>>.broadcast();
      addTearDown(changes.close);
      final connectivity = ConnectivityState(changes: changes.stream);
      var offline = true;
      var sent = 0;
      final uploader = MockWorkoutSessionService();
      when(() => uploader.upsert(any(), any())).thenAnswer((invocation) async {
        if (offline) throw StateError('offline');
        sent++;
        return invocation.positionalArguments[1] as WorkoutSession;
      });
      final rig = _Rig(
        box,
        clock: clock,
        uploader: uploader,
        connectivity: connectivity,
      );
      await rig.recorder.start(_strength);
      clock.advance(const Duration(seconds: 10));
      await rig.recorder.stop();
      await pumpEventQueue();

      offline = false;
      changes.add([ConnectivityResult.wifi]);
      connectivity.markSavedCopy(clock.now);
      connectivity.markNetworkReply();
      await pumpEventQueue();

      expect(sent, 1);
      expect(rig.recorder.notSaved.value, isFalse);
    });

    test('a connection alone sends the finished workout', () async {
      final clock = TestClock();
      final changes = StreamController<List<ConnectivityResult>>.broadcast();
      addTearDown(changes.close);
      var offline = true;
      final uploader = MockWorkoutSessionService();
      when(() => uploader.upsert(any(), any())).thenAnswer((invocation) async {
        if (offline) throw StateError('offline');
        return invocation.positionalArguments[1] as WorkoutSession;
      });
      final rig = _Rig(
        box,
        clock: clock,
        uploader: uploader,
        connectivity: ConnectivityState(changes: changes.stream),
      );
      await rig.recorder.start(_strength);
      await rig.recorder.stop();
      await pumpEventQueue();

      offline = false;
      changes.add([ConnectivityResult.mobile]);
      await pumpEventQueue();

      expect(rig.recorder.notSaved.value, isFalse);
    });

    test('a background retry marks the finished workout day changed', () async {
      final clock = TestClock();
      final connectivity = ConnectivityState();
      final activities = _MockActivities();
      var offline = true;
      final uploader = MockWorkoutSessionService();
      when(() => uploader.upsert(any(), any())).thenAnswer((invocation) async {
        if (offline) throw StateError('offline');
        return invocation.positionalArguments[1] as WorkoutSession;
      });
      final rig = _Rig(
        box,
        clock: clock,
        uploader: uploader,
        connectivity: connectivity,
        activities: activities,
      );
      await rig.recorder.start(_strength);
      clock.advance(const Duration(seconds: 10));
      await rig.recorder.stop();
      await pumpEventQueue();
      verifyNever(() => activities.markChanged(any()));

      offline = false;
      connectivity.markSavedCopy(clock.now);
      connectivity.markNetworkReply();
      await pumpEventQueue();

      verify(() => activities.markChanged('2026-12-11')).called(1);
    });
  });

  test('the app is kept running until the workout ends', () async {
    final clock = TestClock();
    final told = <bool>[];
    Future<void> tell(bool active) async => told.add(active);
    final rig = _Rig(box, clock: clock, keepRunning: tell);
    final started = await rig.recorder.start(_strength);
    await rig.recorder.pause();
    expect(told, [true]);

    final restored = <bool>[];
    final restarted = _Rig(
      box,
      clock: clock,
      keepRunning: (active) async => restored.add(active),
    );
    await restarted.recorder.restore();
    expect(restored, [true]);

    await restarted.recorder.stop();
    expect(restored, [true, false]);

    await rig.recorder.discard(started.clientId);
    expect(told, [true, false]);
  });

  test('a fix from during a pause is not added after resuming', () async {
    final clock = TestClock();
    final source = FakeWorkoutPositionSource();
    final rig = _Rig(box, clock: clock, positionSource: source);
    await rig.recorder.start('run');
    await rig.recorder.pause();
    final pausedAt = clock.now.add(const Duration(seconds: 10));
    clock.advance(const Duration(minutes: 2));
    await rig.recorder.resume();
    await pumpEventQueue();

    source.add(_fix(pausedAt));
    await pumpEventQueue();
    expect(rig.recorder.current!.session.gps, isEmpty);

    source.add(_fix(clock.now));
    await pumpEventQueue();
    expect(rig.recorder.current!.session.gps, hasLength(1));
  });

  test('a long route survives a restart', () async {
    final clock = TestClock();
    final source = FakeWorkoutPositionSource();
    final rig = _Rig(box, clock: clock, positionSource: source);
    final started = await rig.recorder.start('run');
    await pumpEventQueue();
    const count = WorkoutSessionStorage.chunkSize + 5;
    for (var i = 0; i < count; i++) {
      source.add(_fix(clock.now, lat: 12 + i * 0.00005));
      await pumpEventQueue();
      clock.advance(const Duration(seconds: 2));
    }
    final recorded = rig.recorder.current!.session.gps;
    expect(recorded, hasLength(count));
    expect(
      WorkoutSessionStorage(box: box).readMeta(started.clientId)!['session'],
      isNot(contains('gps')),
    );

    final restarted = _Rig(box, clock: clock);
    await restarted.recorder.restore();

    expect(
      restarted.recorder.current!.session.gps.map((point) => point.lat),
      recorded.map((point) => point.lat),
    );
  });

}
