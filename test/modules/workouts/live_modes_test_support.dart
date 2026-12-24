import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/modules/workouts/controllers/live_modes_controller.dart';

import 'live_distance_test_support.dart';

/// Every hand-note slot the row draws, with a distinct line.
DayNotes liveModesNotes() => const DayNotes(
  dayKey: '2026-12-11',
  notes: {
    'workouts.live-modes.07-strap-away': 'fills in later',
    'workouts.live-modes.10-free': 'in it',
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
    required this.notes,
    required this.recorder,
    required this.controller,
  });

  final TestClock clock;
  final Rx<LiveHrState> live;
  final MockLiveHrService liveHr;
  final MockWorkoutSessionService uploader;
  final MockBandSessionService band;
  final MockNotesService notes;
  final WorkoutRecorderService recorder;
  final LiveModesController controller;

  static LiveModesFixture create({
    String sportId = 'badminton',
    WorkoutSeed? fixture,
    bool startFails = false,
    int? bpm = 152,
    LiveHrPhase phase = LiveHrPhase.fresh,
    List<LiveHrSample> samples = const [],
    DayNotes? dayNotes,
    bool uploadFails = false,
    bool notesFail = false,
    bool batteryFails = false,
    TestClock? clock,
    void Function(String clientId)? openSummary,
  }) {
    final liveHr = MockLiveHrService();
    final uploader = MockWorkoutSessionService();
    final band = MockBandSessionService();
    when(() => band.snapshot).thenReturn(const BandSessionSnapshot().obs);
    final notes = MockNotesService();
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
    when(() => notes.fetchDay(any())).thenAnswer((_) async {
      if (notesFail) throw StateError('notes unavailable');
      return dayNotes ?? liveModesNotes();
    });

    final recorder = recorderFor(
      time,
      uploader: uploader,
      fixture: fixture,
      failStart: startFails,
    );
    final controller = LiveModesController(
      sport: sportById(sportId)!,
      recorder: recorder,
      liveHr: liveHr,
      band: band,
      notes: notes,
      now: () => time.now,
      openSummary: openSummary,
    );

    return LiveModesFixture._(
      clock: time,
      live: live,
      liveHr: liveHr,
      uploader: uploader,
      band: band,
      notes: notes,
      recorder: recorder,
      controller: controller,
    );
  }

  /// Registers the controller so a widget under test can find it.
  LiveModesController put() => Get.put(controller);
}
