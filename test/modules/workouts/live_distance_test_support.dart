import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/models/workout_setup.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/data/services/workouts/workout_session_service.dart';
import 'package:heliolytics/data/services/workouts/workout_setup_storage.dart';
import 'package:heliolytics/data/services/workouts/workout_sources.dart';
import 'package:heliolytics/data/services/workouts/workout_track_math.dart';
import 'package:heliolytics/modules/workouts/controllers/live_distance_controller.dart';

import '../../support/hr_zones_support.dart';

/// A clock the tests move by hand.
class TestClock {
  TestClock([DateTime? start]) : now = start ?? DateTime.utc(2026, 12, 11, 9);

  DateTime now;

  void advance(Duration duration) => now = now.add(duration);
}

class MockLiveHrService extends Mock implements LiveHrService {}

class MockWorkoutSessionService extends Mock implements WorkoutSessionService {}

class MockBandSessionService extends Mock implements BandSessionService {}

class MockWorkoutSetupStorage extends Mock implements WorkoutSetupStorage {}

class MockConnectivityState extends Mock implements ConnectivityState {}

class MockNotesService extends Mock implements NotesService {}

/// The values a seeded screen test starts its workout part way through.
class WorkoutSeed {
  const WorkoutSeed({
    required this.accuracyM,
    required this.finding,
    required this.stillSinceSec,
    required this.elapsedSec,
    required this.distanceM,
    required this.paceSecPerKm,
    required this.avgPaceSecPerKm,
    required this.kcal,
    required this.avgHr,
    required this.steps,
    required this.peakBpm,
    required this.zoneMinutes,
  });

  final int accuracyM;
  final bool finding;
  final int stillSinceSec;
  final int elapsedSec;
  final int distanceM;
  final int paceSecPerKm;
  final int avgPaceSecPerKm;
  final int kcal;
  final int avgHr;
  final int steps;
  final int? peakBpm;
  final List<int> zoneMinutes;
}

WorkoutSeed recordingFixture({
  int accuracyM = 4,
  bool finding = false,
  int stillSinceSec = 482,
  int elapsedSec = 1476,
  int distanceM = 4320,
  int paceSecPerKm = 342,
  int avgPaceSecPerKm = 341,
  int kcal = 238,
  int avgHr = 148,
  int steps = 3020,
  int? peakBpm = 176,
  List<int> zoneMinutes = const [1, 3, 12, 7, 2],
}) => WorkoutSeed(
  accuracyM: accuracyM,
  finding: finding,
  stillSinceSec: stillSinceSec,
  elapsedSec: elapsedSec,
  distanceM: distanceM,
  paceSecPerKm: paceSecPerKm,
  avgPaceSecPerKm: avgPaceSecPerKm,
  kcal: kcal,
  avgHr: avgHr,
  steps: steps,
  peakBpm: peakBpm,
  zoneMinutes: zoneMinutes,
);

class _NoopPositionSource implements WorkoutPositionSource {
  @override
  Future<bool> ensurePermission() async => false;

  @override
  Stream<WorkoutPosition> positions() => const Stream.empty();

  @override
  Stream<void> turnedOn() => const Stream.empty();

  @override
  Future<void> stop() async {}
}

class _NoopStepSource implements WorkoutStepSource {
  @override
  Future<bool> ensurePermission() async => false;

  @override
  Stream<int> steps() => const Stream.empty();

  @override
  Future<void> stop() async {}
}

/// A recorder that starts every workout from a [WorkoutSeed], so a screen
/// test gets a workout that is already part way through whatever the sport.
class SeededRecorder extends WorkoutRecorderService {
  SeededRecorder({
    required super.uploader,
    required super.hrZones,
    super.liveHr,
    super.connectivity,
    super.now,
    WorkoutSeed? seed,
    bool failStart = false,
  }) : _seed = seed ?? recordingFixture(),
       _clock = now ?? DateTime.now,
       _failStart = failStart,
       super(
         positionSource: _NoopPositionSource(),
         stepSource: _NoopStepSource(),
       );

  final WorkoutSeed _seed;
  final DateTime Function() _clock;
  final bool _failStart;

  @override
  Future<WorkoutRecording> start(String sportId, {bool outdoor = true}) async {
    if (_failStart) throw StateError('recording unavailable');
    final base = await super.start(sportId, outdoor: outdoor);
    final seed = _seed;
    final now = _clock();
    final finding = seed.finding;
    final elapsed = finding ? 42 : seed.elapsedSec;
    final startedAt = now.subtract(Duration(seconds: elapsed));
    final session = WorkoutSession(
      sportId: sportId,
      sportFamily: WorkoutSportFamily.forSport(
        sportById(sportId)?.family ?? SportFamily.other,
      ),
      state: WorkoutSessionState.recording,
      startedAt: startedAt,
      distanceM: finding ? null : seed.distanceM,
      paceSecPerKm: finding ? null : seed.paceSecPerKm,
      elapsedSec: elapsed,
      steps: finding ? null : seed.steps,
      gps: finding ? const <WorkoutTrackPoint>[] : _seedTrack(startedAt, seed),
    );
    final recording = WorkoutRecording(
      session: session,
      zones: base.zones,
      body: base.body,
      gpsAccuracyM: finding ? null : seed.accuracyM,
      findingGps: finding,
      autoPauseAfter: const Duration(seconds: 480),
      stillSince: finding
          ? null
          : now.subtract(Duration(seconds: seed.stillSinceSec)),
      estimateDistanceM: 4300,
      estimatePaceSecPerKm: 350,
      avgPaceSecPerKm: finding ? null : seed.avgPaceSecPerKm,
      avgBpm: finding ? 141 : seed.avgHr,
      kcal: finding ? null : seed.kcal,
      peakBpm: seed.peakBpm,
      zoneMinutes: seed.zoneMinutes,
      outdoor: outdoor,
    );
    this.recording.value = recording;
    return recording;
  }

  static List<WorkoutTrackPoint> _seedTrack(DateTime startedAt, WorkoutSeed seed) {
    const track = [
      (0, 12.9710, 77.5940),
      (300, 12.9722, 77.5951),
      (600, 12.9731, 77.5964),
      (900, 12.9724, 77.5978),
      (1200, 12.9712, 77.5971),
      (1470, 12.9706, 77.5958),
    ];
    return [
      for (final point in track)
        if (point.$1 <= seed.elapsedSec)
          WorkoutTrackPoint(
            at: startedAt.add(Duration(seconds: point.$1)),
            lat: point.$2,
            lng: point.$3,
            accM: seed.accuracyM,
          ),
    ];
  }
}

SeededRecorder recorderFor(
  TestClock clock, {
  required WorkoutSessionService uploader,
  HrZonesService? hrZones,
  WorkoutSeed? fixture,
  bool failStart = false,
}) => SeededRecorder(
  uploader: uploader,
  hrZones: hrZones ?? resolvedHrZones(),
  seed: fixture ?? recordingFixture(),
  failStart: failStart,
  now: () => clock.now,
);

/// A fake GPS source whose positions a test feeds by hand.
class FakeWorkoutPositionSource implements WorkoutPositionSource {
  FakeWorkoutPositionSource({this.permissionGranted = true});

  bool permissionGranted;
  int permissionRequests = 0;
  int positionSubscriptions = 0;
  final StreamController<WorkoutPosition> _controller =
      StreamController<WorkoutPosition>.broadcast();

  @override
  Future<bool> ensurePermission() async {
    permissionRequests++;
    return permissionGranted;
  }

  @override
  Stream<WorkoutPosition> positions() {
    positionSubscriptions++;
    return _controller.stream;
  }

  final StreamController<void> _turnedOn = StreamController<void>.broadcast();

  @override
  Stream<void> turnedOn() => _turnedOn.stream;

  /// The user turns the phone's Location on.
  void turnOn() => _turnedOn.add(null);

  @override
  Future<void> stop() async {}

  void add(WorkoutPosition position) => _controller.add(position);
  void fail(Object error) => _controller.addError(error);

  Future<void> dispose() => _controller.close();
}

/// A fake pedometer whose cumulative counts a test feeds by hand.
class FakeWorkoutStepSource implements WorkoutStepSource {
  FakeWorkoutStepSource({this.permissionGranted = true});

  bool permissionGranted;
  final StreamController<int> _controller = StreamController<int>.broadcast();

  @override
  Future<bool> ensurePermission() async => permissionGranted;

  @override
  Stream<int> steps() => _controller.stream;

  @override
  Future<void> stop() async {}

  void add(int steps) => _controller.add(steps);

  Future<void> dispose() => _controller.close();
}

/// An upload service that takes every session, for the recorder's own tests.
MockWorkoutSessionService acceptingUploader() {
  final uploader = MockWorkoutSessionService();
  when(() => uploader.upsert(any(), any())).thenAnswer(
    (invocation) async => invocation.positionalArguments[1] as WorkoutSession,
  );
  return uploader;
}

/// The session mocktail uses as the fallback for `any()` arguments.
WorkoutSession liveFallbackSession() => WorkoutSession(
  sportId: 'run',
  state: WorkoutSessionState.recording,
  startedAt: DateTime.utc(2026, 1, 1),
);

/// A controller wired to mocks and a real recorder over a memory fixture.
class LiveDistanceFixture {
  LiveDistanceFixture._({
    required this.clock,
    required this.live,
    required this.offline,
    required this.liveHr,
    required this.uploader,
    required this.band,
    required this.setupStorage,
    required this.connectivity,
    required this.notes,
    required this.recorder,
    required this.controller,
  });

  final TestClock clock;
  final Rx<LiveHrState> live;
  final RxBool offline;
  final MockLiveHrService liveHr;
  final MockWorkoutSessionService uploader;
  final MockBandSessionService band;
  final MockWorkoutSetupStorage setupStorage;
  final MockConnectivityState connectivity;
  final MockNotesService notes;
  final WorkoutRecorderService recorder;
  final LiveDistanceController controller;

  static LiveDistanceFixture create({
    WorkoutSeed? fixture,
    bool startFails = false,
    int bpm = 152,
    bool offline = false,
    bool locationAllowed = true,
    TestClock? clock,
    WorkoutSetup? setup,
    DayNotes? dayNotes,
    bool uploadFails = false,
    void Function(String clientId)? openSummary,
    bool requestLocationAllowed = true,
    Future<bool> Function()? requestLocationPermission,
  }) {
    final liveHr = MockLiveHrService();
    final uploader = MockWorkoutSessionService();
    final band = MockBandSessionService();
    when(() => band.snapshot).thenReturn(const BandSessionSnapshot().obs);
    final setupStorage = MockWorkoutSetupStorage();
    final connectivity = MockConnectivityState();
    final notes = MockNotesService();
    final time = clock ?? TestClock();
    final live = Rx<LiveHrState>(
      LiveHrState(phase: LiveHrPhase.fresh, bpm: bpm, sampledAt: time.now),
    );
    final offlineState = RxBool(offline);

    when(() => liveHr.state).thenReturn(live);
    when(() => liveHr.startMonitoring()).thenAnswer((_) async {});
    when(() => liveHr.stopMonitoring()).thenAnswer((_) async {});
    when(() => uploader.upsert(any(), any())).thenAnswer((invocation) async {
      if (uploadFails) {
        throw StateError('upload unavailable');
      }
      return invocation.positionalArguments[1] as WorkoutSession;
    });
    when(() => band.savedBattery()).thenAnswer((_) async => 84);
    when(() => setupStorage.read(any())).thenAnswer(
      (_) async => setup ?? const WorkoutSetup(outdoor: true),
    );
    when(() => connectivity.offline).thenReturn(offlineState);
    when(
      () => notes.fetchDay(any()),
    ).thenAnswer((_) async => dayNotes ?? livedistanceNotes());

    final recorder = recorderFor(
      time,
      uploader: uploader,
      fixture: fixture,
      failStart: startFails,
    );
    final controller = LiveDistanceController(
      sport: sportById('run')!,
      recorder: recorder,
      liveHr: liveHr,
      band: band,
      setupStorage: setupStorage,
      connectivity: connectivity,
      notes: notes,
      now: () => time.now,
      locationAllowed: () async => locationAllowed,
      requestLocationPermission:
          requestLocationPermission ?? () async => requestLocationAllowed,
      openSummary: openSummary,
    );

    return LiveDistanceFixture._(
      clock: time,
      live: live,
      offline: offlineState,
      liveHr: liveHr,
      uploader: uploader,
      band: band,
      setupStorage: setupStorage,
      connectivity: connectivity,
      notes: notes,
      recorder: recorder,
      controller: controller,
    );
  }

  /// Registers the controller so a widget under test can find it.
  LiveDistanceController put() => Get.put(controller);
}

/// Every hand-note slot the row draws, with a distinct line.
DayNotes livedistanceNotes() => const DayNotes(
  dayKey: '2026-12-11',
  notes: {
    'workouts.live-distance.00-recording': 'smooth',
    'workouts.live-distance.01-paused': 'breathe',
    'workouts.live-distance.04-gps-weak': 'weak GPS',
    'workouts.live-distance.05-looks-like-you-stopped':
        'near resting heart rate',
    'workouts.live-distance.07-finding-gps': 'almost there',
    'workouts.live-distance.10-location-off': "phone can't see you",
  },
);
