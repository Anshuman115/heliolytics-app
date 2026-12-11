import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/modules/workouts/controllers/live_modes_controller.dart';

import 'live_distance_test_support.dart';

/// Every hand-note slot the row draws, with a distinct line.
DayNotes liveModesNotes() => const DayNotes(
  dayKey: '2026-12-11',
  notes: {
    'workouts.live-modes.00-run-intervals': 'hold it',
    'workouts.live-modes.01-indoor-cardio': 'in the zone',
    'workouts.live-modes.02-strength-rest-timer': 'breathe',
    'workouts.live-modes.04-hiit-timer': 'last push',
    'workouts.live-modes.06-games-periods': 'in it',
    'workouts.live-modes.07-strap-away': 'fills in later',
    'workouts.live-modes.08-strength-set-clock': 'steady',
    'workouts.live-modes.09-mind-and-body-lit': 'settling',
  },
);

/// A controller wired to mocks and a real recorder over a memory fixture.
class LiveModesFixture {
  LiveModesFixture._({
    required this.clock,
    required this.live,
    required this.liveHr,
    required this.uploader,
    required this.band,
    required this.setupStorage,
    required this.notes,
    required this.profile,
    required this.recorder,
    required this.controller,
  });

  final TestClock clock;
  final Rx<LiveHrState> live;
  final MockLiveHrService liveHr;
  final MockWorkoutSessionService uploader;
  final MockBandSessionService band;
  final MockWorkoutSetupStorage setupStorage;
  final MockNotesService notes;
  final MockProfileService profile;
  final WorkoutRecorderService recorder;
  final LiveModesController controller;

  static LiveModesFixture create({
    String sportId = 'strength',
    String? fixture,
    WorkoutSetup? setup,
    int? bpm = 152,
    LiveHrPhase phase = LiveHrPhase.fresh,
    List<LiveHrSample> samples = const [],
    DayNotes? dayNotes,
    bool uploadFails = false,
    bool notesFail = false,
    bool batteryFails = false,
    TestClock? clock,
  }) {
    final liveHr = MockLiveHrService();
    final uploader = MockWorkoutSessionService();
    final band = MockBandSessionService();
    final setupStorage = MockWorkoutSetupStorage();
    final notes = MockNotesService();
    final profile = MockProfileService();
    final time = clock ?? TestClock();
    final live = Rx<LiveHrState>(
      LiveHrState(
        phase: phase,
        bpm: bpm,
        sampledAt: time.now,
        recentSamples: samples,
      ),
    );

    when(() => liveHr.state).thenReturn(live);
    when(() => liveHr.startMonitoring()).thenAnswer((_) async {});
    when(() => liveHr.stopMonitoring()).thenAnswer((_) async {});
    when(() => uploader.upsert(any(), any())).thenAnswer((invocation) async {
      if (uploadFails) {
        throw StateError('upload unavailable');
      }
      return invocation.positionalArguments[1] as WorkoutSession;
    });
    when(() => band.savedBattery()).thenAnswer((_) async {
      if (batteryFails) throw StateError('battery unavailable');
      return 84;
    });
    when(() => setupStorage.read(any())).thenAnswer((_) async {
      final sport = sportById(sportId)!;
      return setup ?? WorkoutSetup.defaultsFor(sport);
    });
    when(() => notes.fetchDay(any())).thenAnswer((_) async {
      if (notesFail) throw StateError('notes unavailable');
      return dayNotes ?? liveModesNotes();
    });
    when(() => profile.fetchProfile()).thenAnswer(
      (_) async => UserProfileDetails(birthDate: DateTime.utc(1992, 6, 15)),
    );

    final recorder = recorderFor(time, fixture: fixture);
    final controller = LiveModesController(
      sport: sportById(sportId)!,
      recorder: recorder,
      liveHr: liveHr,
      uploader: uploader,
      band: band,
      setupStorage: setupStorage,
      notes: notes,
      profile: profile,
      now: () => time.now,
    );

    return LiveModesFixture._(
      clock: time,
      live: live,
      liveHr: liveHr,
      uploader: uploader,
      band: band,
      setupStorage: setupStorage,
      notes: notes,
      profile: profile,
      recorder: recorder,
      controller: controller,
    );
  }

  /// Registers the controller so a widget under test can find it.
  LiveModesController put() => Get.put(controller);
}
