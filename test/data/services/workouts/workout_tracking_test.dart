import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/models/workout_setup.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/data/services/workouts/workout_session_storage.dart';
import 'package:heliolytics/data/services/workouts/workout_track_math.dart';
import 'package:heliolytics/modules/workouts/controllers/live_distance_controller.dart';

import '../../../support/hr_zones_support.dart';
import '../../../modules/workouts/live_distance_test_support.dart';

Future<void> _flush() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

class _Rig {
  _Rig({
    TestClock? clock,
    FakeWorkoutPositionSource? positionSource,
    FakeWorkoutStepSource? stepSource,
    WorkoutSessionStorage? storage,
  }) : clock = clock ?? TestClock(),
       positions = positionSource ?? FakeWorkoutPositionSource(),
       steps = stepSource ?? FakeWorkoutStepSource(),
       liveHr = MockLiveHrService() {
    live = Rx<LiveHrState>(LiveHrState(bpm: 152, sampledAt: this.clock.now));
    when(() => liveHr.state).thenReturn(live);
    when(() => liveHr.startMonitoring()).thenAnswer((_) async {});
    when(() => liveHr.stopMonitoring()).thenAnswer((_) async {});
    recorder = WorkoutRecorderService(
      uploader: uploader,
      hrZones: resolvedHrZones(),
      storage: storage,
      liveHr: liveHr,
      positionSource: positions,
      stepSource: steps,
      now: () => this.clock.now,
    )..onInit();
  }

  final TestClock clock;
  final FakeWorkoutPositionSource positions;
  final FakeWorkoutStepSource steps;
  final MockLiveHrService liveHr;
  final MockWorkoutSessionService uploader = acceptingUploader();
  late final Rx<LiveHrState> live;
  late final WorkoutRecorderService recorder;

  Future<void> feedPosition(
    Duration sinceStart,
    double lat,
    double lng, {
    double accuracyM = 4,
  }) async {
    final at = recorder.session!.startedAt.add(sinceStart);
    positions.add(
      WorkoutPosition(at: at, lat: lat, lng: lng, accuracyM: accuracyM),
    );
    await _flush();
  }
}

void main() {
  setUpAll(() => registerFallbackValue(liveFallbackSession()));

  group('GPS fixes', () {
    test('a failed stream is reported and opened again on request', () async {
      final rig = _Rig();
      await rig.recorder.start('run');
      expect(rig.positions.positionSubscriptions, 1);

      rig.positions.fail(StateError('location off'));
      await _flush();
      expect(rig.recorder.positionFailed.value, isTrue);
      expect(rig.recorder.isRunning, isTrue);

      await rig.recorder.startGpsTracking();
      expect(rig.positions.positionSubscriptions, 2);
      expect(rig.recorder.positionFailed.value, isFalse);

      await rig.feedPosition(const Duration(seconds: 5), 12.9710, 77.5940);
      expect(rig.recorder.session?.gps, hasLength(1));
    });

    test('GPS starts again by itself when Location is turned on', () async {
      final rig = _Rig();
      await rig.recorder.start('run');
      rig.positions.turnOn();
      await _flush();
      expect(rig.positions.positionSubscriptions, 1);

      rig.positions.fail(StateError('location off'));
      await _flush();
      rig.positions.turnOn();
      await _flush();
      expect(rig.positions.positionSubscriptions, 2);
      expect(rig.recorder.positionFailed.value, isFalse);

      await rig.recorder.pause();
      rig.positions.turnOn();
      await _flush();
      expect(rig.positions.positionSubscriptions, 2);
    });

    test('losing GPS keeps the measured distance and adds steps', () async {
      final rig = _Rig();
      await rig.recorder.start('run');
      rig.steps.add(1000);
      await rig.feedPosition(Duration.zero, 12.9710, 77.5940);
      await rig.feedPosition(const Duration(seconds: 10), 12.9720, 77.5940);
      rig.steps.add(1140);
      await _flush();
      await rig.feedPosition(const Duration(seconds: 20), 12.9730, 77.5940);
      final measured = rig.recorder.session!.distanceM!;
      expect(measured, closeTo(222, 2));
      expect(rig.recorder.distanceFor(steps: true), measured);

      rig.positions.fail(StateError('location off'));
      await _flush();
      expect(rig.recorder.distanceFor(steps: true), measured);

      rig.clock.advance(const Duration(seconds: 60));
      rig.steps.add(1240);
      await _flush();
      expect(rig.recorder.session!.distanceM, measured);
      expect(rig.recorder.distanceFor(steps: true), measured + 78);

      final finished = await rig.recorder.stop();
      expect(finished!.session.distanceM, measured + 78);
    });

    test('a workout that ends with GPS keeps the GPS distance', () async {
      final rig = _Rig();
      await rig.recorder.start('run');
      rig.steps.add(1000);
      await rig.feedPosition(Duration.zero, 12.9710, 77.5940);
      await rig.feedPosition(const Duration(seconds: 10), 12.9720, 77.5940);
      rig.steps.add(1500);
      await _flush();
      final measured = rig.recorder.session!.distanceM;

      final finished = await rig.recorder.stop();
      expect(finished!.session.distanceM, measured);
    });

    test('a fed position track records distance, pace and route points', () async {
      final rig = _Rig();
      await rig.recorder.start('run');
      expect(rig.recorder.session?.gps, isEmpty);

      await rig.feedPosition(Duration.zero, 12.9710, 77.5940);
      await rig.feedPosition(const Duration(seconds: 10), 12.9720, 77.5940);
      await rig.feedPosition(const Duration(seconds: 20), 12.9730, 77.5940);

      final session = rig.recorder.session!;
      expect(session.gps, hasLength(3));
      expect(session.gps.last.lat, 12.9730);
      expect(session.gps.last.accM, 4);
      expect(session.gps.first.distanceM, 0);
      expect(session.gps.last.distanceM, greaterThan(200));
      expect(session.distanceM, session.gps.last.distanceM);
      expect(session.paceSecPerKm, greaterThan(0));
      expect(rig.recorder.current?.findingGps, isFalse);
      expect(rig.recorder.current?.stillSince, isNotNull);
    });

    test('low accuracy fixes are ignored and weak GPS is flagged', () async {
      final rig = _Rig();
      await rig.recorder.start('run');
      await rig.feedPosition(Duration.zero, 12.9710, 77.5940);
      await rig.feedPosition(
        const Duration(seconds: 10),
        12.9720,
        77.5940,
        accuracyM: 48,
      );

      final recording = rig.recorder.current!;
      expect(recording.gpsAccuracyM, 48);
      expect(recording.findingGps, isFalse);
      expect(rig.recorder.weakFix, isTrue);
      expect(recording.session.gps, hasLength(1));
      expect(recording.session.distanceM, 0);
    });

    test('permission denial leaves the workout without GPS fixes', () async {
      final positions = FakeWorkoutPositionSource(permissionGranted: false);
      final rig = _Rig(positionSource: positions);
      final recording = await rig.recorder.start('run');

      expect(recording.findingGps, isFalse);
      expect(recording.gpsAccuracyM, isNull);
      expect(recording.session.gps, isEmpty);
    });

    test('steps distance fills the estimate for a weak or absent fix', () async {
      final rig = _Rig();
      await rig.recorder.start('run');
      rig.steps.add(1000);
      await _flush();
      rig.steps.add(1500);
      rig.clock.advance(const Duration(seconds: 390));
      await _flush();

      final recording = rig.recorder.current!;
      expect(recording.session.steps, 500);
      expect(recording.estimateDistanceM, 390);
      expect(recording.estimatePaceSecPerKm, 1000);
    });

    test('starts finding GPS until a good fix arrives', () async {
      final rig = _Rig();
      final recording = await rig.recorder.start('run');
      expect(recording.findingGps, isTrue);
      expect(recording.gpsAccuracyM, isNull);
    });
  });

  group('still question and resume', () {
    test('asks after the threshold and resets when movement resumes', () async {
      final rig = _Rig();
      await rig.recorder.start('run');
      await rig.feedPosition(Duration.zero, 12.9710, 77.5940);
      final started = rig.clock.now;
      rig.clock.advance(const Duration(minutes: 8));
      expect(rig.recorder.asksStillAt(rig.clock.now), isTrue);

      await rig.feedPosition(
        const Duration(minutes: 8, seconds: 1),
        12.9720,
        77.5940,
      );
      expect(rig.recorder.asksStillAt(rig.clock.now), isFalse);
      expect(
        rig.recorder.current?.stillSince,
        started.add(const Duration(minutes: 8, seconds: 1)),
      );
    });
  });

  group('samples', () {
    test('route points upload as samples with lat, lng, accM, hr and distance', () async {
      final rig = _Rig();
      await rig.recorder.start('run');
      await rig.recorder.recordHrSample(
        rig.clock.now.add(const Duration(seconds: 5)),
        140,
      );
      await rig.feedPosition(const Duration(seconds: 5), 12.9710, 77.5940);
      await rig.feedPosition(const Duration(seconds: 15), 12.9720, 77.5940);
      await rig.recorder.pause();
      await pumpEventQueue();

      final session = verify(
        () => rig.uploader.upsert(any(), captureAny()),
      ).captured.cast<WorkoutSession>().last;
      final samples = (session.toRequestJson('w_1')['samples'] as List)
          .cast<Map<String, dynamic>>();
      final route = samples.where((row) => row.containsKey('lat')).toList();
      expect(route, hasLength(2));
      expect(route.first.keys, containsAll(['ts', 'lat', 'lng', 'accM', 'hr', 'distanceM']));
      expect(route.first['lat'], 12.9710);
      expect(route.first['lng'], 77.5940);
      expect(route.first['accM'], 4);
      expect(route.first['hr'], 140);
      expect(route.last['distanceM'], greaterThan(100));

      final hrOnly = samples.where(
        (row) => row.containsKey('hr') && !row.containsKey('lat'),
      );
      expect(hrOnly, isEmpty);
    });

    test('heart-rate readings without a position stay plain samples', () async {
      final rig = _Rig();
      await rig.recorder.start('strength');
      for (var i = 0; i < 3; i++) {
        await rig.recorder.recordHrSample(
          rig.clock.now.add(Duration(seconds: i)),
          140 + i,
        );
      }
      await rig.recorder.pause();
      await pumpEventQueue();

      final session = verify(
        () => rig.uploader.upsert(any(), captureAny()),
      ).captured.cast<WorkoutSession>().last;
      final samples = (session.toRequestJson('w_1')['samples'] as List)
          .cast<Map<String, dynamic>>();
      expect(samples, hasLength(3));
      expect(samples.first['hr'], 140);
      expect(samples.first, isNot(contains('lat')));
    });
  });

  group('pause', () {
    test('ground covered while paused adds no distance', () async {
      final rig = _Rig();
      await rig.recorder.start('run');
      await rig.feedPosition(Duration.zero, 12.9710, 77.5940);
      await rig.feedPosition(const Duration(seconds: 10), 12.9720, 77.5940);
      final before = rig.recorder.session!.distanceM!;

      rig.clock.advance(const Duration(seconds: 20));
      await rig.recorder.pause();
      rig.clock.advance(const Duration(seconds: 300));
      await rig.recorder.resume();
      // About 500 m north of where the pause began.
      await rig.feedPosition(const Duration(seconds: 321), 12.9765, 77.5940);

      expect(rig.recorder.session!.distanceM, before);
      expect(rig.recorder.session!.gps.last.distanceM, before);

      await rig.feedPosition(const Duration(seconds: 331), 12.9775, 77.5940);

      expect(rig.recorder.session!.distanceM, closeTo(before + 111, 2));
    });
  });

  group('controller states', () {
    test('location denied shows the location-off state and steps distance', () async {
      final positions = FakeWorkoutPositionSource(permissionGranted: false);
      final steps = FakeWorkoutStepSource();
      final rig = _Rig(positionSource: positions, stepSource: steps);
      final setupStorage = MockWorkoutSetupStorage();
      final connectivity = MockConnectivityState();
      final notes = MockNotesService();
      final band = MockBandSessionService();
      when(() => setupStorage.read(any())).thenAnswer(
        (_) async => const WorkoutSetup(outdoor: true),
      );
      when(() => connectivity.offline).thenReturn(RxBool(false));
      when(() => notes.fetchDay(any())).thenAnswer(
        (_) async => livedistanceNotes(),
      );
      when(() => band.savedBattery()).thenAnswer((_) async => 84);
      final controller = LiveDistanceController(
        sport: sportById('run')!,
        recorder: rig.recorder,
        liveHr: rig.liveHr,
        band: band,
        setupStorage: setupStorage,
        connectivity: connectivity,
        notes: notes,
        now: () => rig.clock.now,
        locationAllowed: () async => false,
        requestLocationPermission: () async => true,
      );

      await controller.load();
      expect(controller.state, LiveDistanceState.locationOff);
      expect(controller.locationOff, isTrue);
      expect(controller.usesSteps, isTrue);

      rig.steps.add(0);
      await _flush();
      rig.steps.add(500);
      rig.clock.advance(const Duration(seconds: 390));
      await _flush();
      expect(controller.distanceM, 390);
      expect(controller.distanceApproximate, isTrue);
      expect(controller.state, LiveDistanceState.locationOff);

      positions.permissionGranted = true;
      await controller.requestLocation();
      expect(controller.locationGranted.value, isTrue);
      expect(controller.state, LiveDistanceState.findingGps);

      await rig.feedPosition(Duration.zero, 12.9710, 77.5940);
      expect(controller.state, LiveDistanceState.recording);
      expect(rig.recorder.session?.gps, hasLength(1));
    });
  });

  group('restore after process death', () {
    late Directory directory;
    late Box<String> box;

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('heliolytics-gps-');
      Hive.init(directory.path);
      box = await Hive.openBox<String>('workout_session_test_box');
    });

    tearDown(() async {
      await box.close();
      await directory.delete(recursive: true);
    });

    test('route points survive and upload with the restored session', () async {
      final clock = TestClock();
      final first = _Rig(
        clock: clock,
        storage: WorkoutSessionStorage(box: box),
      );
      await first.recorder.start('run');
      await first.feedPosition(Duration.zero, 12.9710, 77.5940);
      await first.feedPosition(const Duration(seconds: 10), 12.9720, 77.5940);
      await _flush();
      final routeBefore = first.recorder.session!.gps;

      final second = _Rig(
        clock: clock,
        storage: WorkoutSessionStorage(box: box),
      );
      await second.recorder.restore();

      final restored = second.recorder.current!;
      expect(restored.session.gps, hasLength(routeBefore.length));
      expect(restored.session.gps.last.lat, 12.9720);
      expect(restored.session.distanceM, greaterThan(100));
      final session = verify(
        () => second.uploader.upsert(any(), captureAny()),
      ).captured.cast<WorkoutSession>().last;
      final samples = (session.toRequestJson('w_1')['samples'] as List)
          .cast<Map<String, dynamic>>();
      expect(samples.where((row) => row.containsKey('lat')), hasLength(2));
    });
  });
}
