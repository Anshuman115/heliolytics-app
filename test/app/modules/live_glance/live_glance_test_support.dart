import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_live_glance.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_setup_storage.dart';
import 'package:heliolytics/app/modules/live_glance/controllers/live_glance_controller.dart';

import '../../../support/hr_zones_support.dart';

class MockWorkoutRecorderService extends Mock
    implements WorkoutRecorderService {}

class MockLiveHrService extends Mock implements LiveHrService {}

class MockWorkoutSetupStorage extends Mock implements WorkoutSetupStorage {}

class MockBandSessionService extends Mock implements BandSessionService {}

/// A clock the tests move by hand.
class GlanceClock {
  GlanceClock([DateTime? start]) : now = start ?? DateTime.utc(2026, 12, 11, 9);

  DateTime now;

  void advance(Duration duration) => now = now.add(duration);
}

/// The mutable answers the recorder mock gives the controller.
class GlanceAnswers {
  GlanceAnswers({
    this.asksStill = false,
    this.elapsedNow = 1476,
    this.battery = 84,
  });

  /// What [WorkoutRecorderService.asksStillAt] returns.
  bool asksStill;

  /// What [WorkoutRecorderService.elapsedSecAt] returns.
  int elapsedNow;

  /// What [BandSessionService.savedBattery] returns.
  int? battery;

  /// What [WorkoutRecorderService.notSaved] holds.
  final RxBool notSaved = false.obs;

  bool dismissed = false;
}

/// The recording the glance reads, with the values a test needs changed.
WorkoutRecording glanceRecording({
  GlanceClock? clock,
  String sportId = 'run',
  WorkoutSportFamily family = WorkoutSportFamily.distance,
  WorkoutSessionState state = WorkoutSessionState.recording,
  int elapsedSec = 1476,
  int? distanceM = 4320,
  int? paceSecPerKm = 342,
  int? gpsAccuracyM = 4,
  bool findingGps = false,
  int stillSinceSec = 482,
  List<WorkoutPause> pauses = const <WorkoutPause>[],
  int? avgBpm = 148,
  int? kcal = 238,
  int estimateDistanceM = 4300,
  int estimatePaceSecPerKm = 350,
}) {
  final time = clock ?? GlanceClock();
  final startedAt = time.now.subtract(Duration(seconds: elapsedSec));
  return WorkoutRecording(
    session: WorkoutSession(
      sportId: sportId,
      sportFamily: family,
      state: state,
      startedAt: startedAt,
      distanceM: distanceM,
      paceSecPerKm: paceSecPerKm,
      elapsedSec: elapsedSec,
      pauses: pauses,
    ),
    zones: testHrZoneProfile,
    gpsAccuracyM: gpsAccuracyM,
    findingGps: findingGps,
    autoPauseAfter: const Duration(seconds: 480),
    stillSince: time.now.subtract(Duration(seconds: stillSinceSec)),
    estimateDistanceM: estimateDistanceM,
    estimatePaceSecPerKm: estimatePaceSecPerKm,
    avgPaceSecPerKm: 341,
    avgBpm: avgBpm,
    kcal: kcal,
  );
}

/// A controller wired to mock services.
class LiveGlanceFixture {
  LiveGlanceFixture._({
    required this.clock,
    required this.answers,
    required this.recording,
    required this.stillDismissed,
    required this.live,
    required this.recorder,
    required this.liveHr,
    required this.setupStorage,
    required this.band,
    required this.controller,
  });

  final GlanceClock clock;
  final GlanceAnswers answers;
  final Rxn<WorkoutRecording> recording;
  final RxBool stillDismissed;
  final Rx<LiveHrState> live;
  final MockWorkoutRecorderService recorder;
  final MockLiveHrService liveHr;
  final MockWorkoutSetupStorage setupStorage;
  final MockBandSessionService band;
  final LiveGlanceController controller;

  static LiveGlanceFixture create({
    WorkoutRecording? recording,
    GlanceClock? clock,
    int? bpm = 152,
    WorkoutLiveGlanceService? glance,
    WorkoutSetup? setup = const WorkoutSetup(
      goal: DistanceGoal.distance,
      distanceM: 8000,
    ),
    bool setupReadFails = false,
    bool asksStill = false,
    int? elapsedNow,
    int? battery = 84,
  }) {
    final time = clock ?? GlanceClock();
    final recorder = MockWorkoutRecorderService();
    final liveHr = MockLiveHrService();
    final setupStorage = MockWorkoutSetupStorage();
    final band = MockBandSessionService();

    final rec = Rxn<WorkoutRecording>(recording);
    final stillAway = false.obs;
    final live = Rx<LiveHrState>(
      LiveHrState(phase: LiveHrPhase.fresh, bpm: bpm, sampledAt: time.now),
    );
    final answers = GlanceAnswers(
      asksStill: asksStill,
      elapsedNow: elapsedNow ?? recording?.session.elapsedSec ?? 1476,
      battery: battery,
    );

    when(() => recorder.recording).thenReturn(rec);
    when(() => recorder.current).thenAnswer((_) => rec.value);
    when(() => recorder.session).thenAnswer((_) => rec.value?.session);
    when(() => recorder.needsSteps).thenAnswer((_) {
      final value = rec.value;
      if (value == null) return false;
      final accuracy = value.gpsAccuracyM;
      return value.findingGps ||
          (accuracy != null && accuracy > WorkoutRecorderService.weakAccuracyM);
    });
    when(() => recorder.distanceFor(steps: any(named: 'steps'))).thenAnswer((
      invocation,
    ) {
      final value = rec.value;
      if (value == null) return null;
      final steps = invocation.namedArguments[#steps] as bool;
      return steps ? value.estimateDistanceM : value.session.distanceM;
    });
    when(() => recorder.paceFor(steps: any(named: 'steps'))).thenAnswer((
      invocation,
    ) {
      final value = rec.value;
      if (value == null) return null;
      final steps = invocation.namedArguments[#steps] as bool;
      return steps ? value.estimatePaceSecPerKm : value.session.paceSecPerKm;
    });
    when(() => recorder.stillDismissed).thenReturn(stillAway);
    when(() => recorder.notSaved).thenReturn(answers.notSaved);
    when(() => recorder.retryUpload()).thenAnswer((_) async {});
    when(
      () => recorder.asksStillAt(any()),
    ).thenAnswer((_) => answers.asksStill);
    when(
      () => recorder.elapsedSecAt(any()),
    ).thenAnswer((_) => answers.elapsedNow);
    when(() => recorder.pause()).thenAnswer((_) async => rec.value);
    when(() => recorder.resume()).thenAnswer((_) async => rec.value);
    when(() => recorder.lap()).thenAnswer((_) async => rec.value);
    when(() => recorder.stopAtStill()).thenAnswer((_) async => rec.value);
    when(() => recorder.dismissStill()).thenAnswer((_) {
      answers.dismissed = true;
      stillAway.value = true;
    });

    when(() => liveHr.state).thenReturn(live);
    when(() => setupStorage.read(any())).thenAnswer((_) async {
      if (setupReadFails) throw StateError('storage unavailable');
      return setup;
    });
    when(() => band.savedBattery()).thenAnswer((_) async => answers.battery);

    final controller = LiveGlanceController(
      recorder: recorder,
      liveHr: liveHr,
      setupStorage: setupStorage,
      band: band,
      glance: glance,
      now: () => time.now,
    );

    return LiveGlanceFixture._(
      clock: time,
      answers: answers,
      recording: rec,
      stillDismissed: stillAway,
      live: live,
      recorder: recorder,
      liveHr: liveHr,
      setupStorage: setupStorage,
      band: band,
      controller: controller,
    );
  }

  /// Starts the controller's workers and ticker.
  void init() => controller.onInit();

  /// Stops the ticker and the workers.
  void dispose() => controller.onClose();
}

/// Registers the services the glance controller reads, for the shell's tests.
LiveGlanceFixture registerLiveGlanceServices() {
  final fixture = LiveGlanceFixture.create();
  _stubLifecycle(fixture.recorder);
  _stubLifecycle(fixture.liveHr);
  _stubLifecycle(fixture.band);
  Get.put<WorkoutRecorderService>(fixture.recorder);
  Get.put<LiveHrService>(fixture.liveHr);
  Get.put<WorkoutSetupStorage>(fixture.setupStorage);
  Get.put<BandSessionService>(fixture.band);
  return fixture;
}

/// Gives a mocked service the GetX lifecycle callbacks a `Get.put` runs.
void _stubLifecycle(Object service) {
  when(
    () => (service as GetxService).onStart,
  ).thenReturn(InternalFinalCallback<void>(callback: () {}));
  when(
    () => (service as GetxService).onDelete,
  ).thenReturn(InternalFinalCallback<void>(callback: () {}));
}
