import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_session_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_setup_storage.dart';
import 'package:heliolytics/app/modules/workouts/controllers/live_distance_controller.dart';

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

class MockProfileService extends Mock implements ProfileService {}

const String liveCapabilityAsset =
    'assets/fixtures/capabilities/workout-recording.json';
const String liveRouteAsset = 'assets/fixtures/routes/workout-session.json';

/// The capability fixture the recorder runs on, with the values a test needs
/// changed.
String recordingFixture({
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
  List<int> lapSecs = const [482, 471, 463],
  int? startBpm = 76,
  int? peakBpm = 176,
  List<int> zoneMinutes = const [1, 3, 12, 7, 2],
  String? exercise = 'Bench press',
  List<Map<String, Object?>> events = _modeEvents,
  List<Map<String, Object?>> peakHrByRound = _roundPeaks,
  int? effort = 3,
}) => jsonEncode({
  'elapsedSec': elapsedSec,
  'distanceM': distanceM,
  'paceSecPerKm': paceSecPerKm,
  'avgPaceSecPerKm': avgPaceSecPerKm,
  'steps': steps,
  'kcal': kcal,
  'avgHr': avgHr,
  'findingAvgHr': 141,
  'startBpm': startBpm,
  'peakBpm': peakBpm,
  'zoneMinutes': zoneMinutes,
  'exercise': exercise,
  'autoPauseAfterSec': 480,
  'stillSinceSec': stillSinceSec,
  'gps': {
    'accuracyM': accuracyM,
    'finding': finding,
    'findingElapsedSec': 42,
    'track': [
      {'atSec': 0, 'lat': 12.9710, 'lng': 77.5940},
      {'atSec': 300, 'lat': 12.9722, 'lng': 77.5951},
      {'atSec': 600, 'lat': 12.9731, 'lng': 77.5964},
      {'atSec': 900, 'lat': 12.9724, 'lng': 77.5978},
      {'atSec': 1200, 'lat': 12.9712, 'lng': 77.5971},
      {'atSec': 1470, 'lat': 12.9706, 'lng': 77.5958},
    ],
  },
  'stepsEstimate': {'distanceM': 4300, 'paceSecPerKm': 350},
  'laps': [
    for (final sec in lapSecs) {'sec': sec},
  ],
  'events': events,
  'peakHrByRound': peakHrByRound,
  'effort': effort,
});

/// The marks the bundled capability fixture has already recorded.
const List<Map<String, Object?>> _modeEvents = [
  {'type': 'rep', 'n': 1, 'atSec': 420},
  {'type': 'rep', 'n': 2, 'atSec': 840},
  {'type': 'set', 'n': 1, 'reps': 10, 'kg': 60, 'durationSec': 48, 'atSec': 48},
  {'type': 'set', 'n': 2, 'reps': 9, 'kg': 60, 'durationSec': 52, 'atSec': 226},
  {'type': 'round', 'n': 1, 'atSec': 300},
  {'type': 'round', 'n': 2, 'atSec': 600},
  {'type': 'round', 'n': 3, 'atSec': 900},
  {'type': 'round', 'n': 4, 'atSec': 1200},
  {'type': 'period', 'n': 1, 'atSec': 0},
];

const List<Map<String, Object?>> _roundPeaks = [
  {'round': 1, 'bpm': 162},
  {'round': 2, 'bpm': 168},
  {'round': 3, 'bpm': 172},
  {'round': 4, 'bpm': 176},
];

WorkoutRecorderService recorderFor(
  TestClock clock, {
  required WorkoutSessionService uploader,
  String? fixture,
}) {
  final source = fixture ?? recordingFixture();
  return WorkoutRecorderService(
    uploader: uploader,
    fixtures: FixtureStore(bundle: MemoryBundle({liveCapabilityAsset: source})),
    now: () => clock.now,
  );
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
    required this.profile,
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
  final MockProfileService profile;
  final WorkoutRecorderService recorder;
  final LiveDistanceController controller;

  static LiveDistanceFixture create({
    String? fixture,
    int bpm = 152,
    bool offline = false,
    bool locationAllowed = true,
    TestClock? clock,
    WorkoutSetup? setup,
    DayNotes? dayNotes,
    bool uploadFails = false,
  }) {
    final liveHr = MockLiveHrService();
    final uploader = MockWorkoutSessionService();
    final band = MockBandSessionService();
    final setupStorage = MockWorkoutSetupStorage();
    final connectivity = MockConnectivityState();
    final notes = MockNotesService();
    final profile = MockProfileService();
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
      (_) async =>
          setup ??
          const WorkoutSetup(
            goal: DistanceGoal.distance,
            distanceM: 8000,
            outdoor: true,
          ),
    );
    when(() => connectivity.offline).thenReturn(offlineState);
    when(
      () => notes.fetchDay(any()),
    ).thenAnswer((_) async => dayNotes ?? livedistanceNotes());
    when(() => profile.fetchProfile()).thenAnswer(
      (_) async => UserProfileDetails(birthDate: DateTime.utc(1992, 6, 15)),
    );

    final recorder = recorderFor(time, uploader: uploader, fixture: fixture);
    final controller = LiveDistanceController(
      sport: sportById('run')!,
      recorder: recorder,
      liveHr: liveHr,
      band: band,
      setupStorage: setupStorage,
      connectivity: connectivity,
      notes: notes,
      profile: profile,
      now: () => time.now,
      locationAllowed: () async => locationAllowed,
      requestLocationPermission: () async => true,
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
      profile: profile,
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
    'workouts.live-distance.03-hold-to-stop': 'smooth',
    'workouts.live-distance.04-gps-weak': 'weak GPS',
    'workouts.live-distance.05-looks-like-you-stopped':
        'near resting heart rate',
    'workouts.live-distance.07-finding-gps': 'almost there',
    'workouts.live-distance.10-location-off': "phone can't see you",
  },
);

class MemoryBundle extends CachingAssetBundle {
  MemoryBundle(this.values);

  final Map<String, String> values;

  @override
  Future<ByteData> load(String key) async {
    final value = values[key];
    if (value == null) {
      throw FlutterError('Unable to load asset: $key');
    }
    return ByteData.sublistView(utf8.encode(value));
  }
}

/// The bundled capability fixture as a bundle, for the recorder's own tests.
MemoryBundle bundledCapability() => MemoryBundle({
  liveCapabilityAsset: File(liveCapabilityAsset).readAsStringSync(),
});
