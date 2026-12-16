import 'dart:math' as math;

import 'package:get/get.dart';
import 'package:synchronized/synchronized.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/hr_zones.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/models/workout_recording_seed.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_session_service.dart';

/// The phone values a live workout shows: the session the phone uploads plus
/// the readings the screen draws around it.
class WorkoutRecording {
  const WorkoutRecording({
    required this.session,
    required this.zones,
    required this.gpsAccuracyM,
    required this.findingGps,
    required this.autoPauseAfter,
    required this.stillSince,
    required this.estimateDistanceM,
    required this.estimatePaceSecPerKm,
    required this.avgPaceSecPerKm,
    required this.avgBpm,
    required this.kcal,
    this.startBpm,
    this.peakBpm,
    this.zoneMinutes = const <int>[],
    this.exercise,
  });

  final WorkoutSession session;

  /// The maximum heart rate, zone starts and revision the workout started
  /// with. They stay the same for the whole workout, whatever the profile
  /// does meanwhile.
  final HrZoneProfile zones;

  /// The latest GPS fix's accuracy in metres; null while finding a fix.
  final int? gpsAccuracyM;

  /// True while the phone has no GPS fix yet.
  final bool findingGps;

  /// How long without movement the phone waits before offering to end.
  final Duration autoPauseAfter;

  /// When the phone last saw movement; null while finding a fix.
  final DateTime? stillSince;

  /// Distance and pace estimated from steps, for a weak or absent fix.
  final int estimateDistanceM;
  final int estimatePaceSecPerKm;

  final int? avgPaceSecPerKm;
  final int? avgBpm;
  final int? kcal;

  /// The heart rate when the workout started, for the drop since then.
  final int? startBpm;

  /// The workout's peak heart rate so far.
  final int? peakBpm;

  /// Minutes spent in zones 1 to 5, in order.
  final List<int> zoneMinutes;

  /// The exercise the demo strength plan runs.
  final String? exercise;

  /// The id the session is stored under on the server: the instant it started.
  String get clientId => 'w_${session.startedAt.millisecondsSinceEpoch}';

  WorkoutRecording copyWith({WorkoutSession? session}) => WorkoutRecording(
    session: session ?? this.session,
    zones: zones,
    gpsAccuracyM: gpsAccuracyM,
    findingGps: findingGps,
    autoPauseAfter: autoPauseAfter,
    stillSince: stillSince,
    estimateDistanceM: estimateDistanceM,
    estimatePaceSecPerKm: estimatePaceSecPerKm,
    avgPaceSecPerKm: avgPaceSecPerKm,
    avgBpm: avgBpm,
    kcal: kcal,
    startBpm: startBpm,
    peakBpm: peakBpm,
    zoneMinutes: zoneMinutes,
    exercise: exercise,
  );
}

/// Runs the phone side of a live workout: start, pause, resume, lap and stop,
/// and the readings they carry.
///
/// Ticket 136 replaces the source with real GPS, pedometer, timer, energy and
/// heart-rate readings. Until then every live workout is seeded from
/// `assets/fixtures/capabilities/workout-recording.json`, so the screen shows
/// the ability the app does not have yet.
class WorkoutRecorderService extends GetxService {
  WorkoutRecorderService({
    required WorkoutSessionService uploader,
    required HrZonesService hrZones,
    FixtureStore? fixtures,
    DateTime Function()? now,
  }) : _uploader = uploader,
       _hrZones = hrZones,
       _fixtures = fixtures ?? FixtureStore(),
       _now = now ?? DateTime.now;

  /// The capability fixture that stands in for the missing phone sources.
  static const String capability = 'workout-recording';

  /// A GPS fix worse than this many metres is weak, so distance and pace come
  /// from steps instead.
  static const int weakAccuracyM = 25;

  final WorkoutSessionService _uploader;
  final HrZonesService _hrZones;
  final FixtureStore _fixtures;
  final DateTime Function() _now;

  /// Serialises uploads so they reach the server in the order they were made.
  final Lock _uploadLock = Lock();

  final Rx<WorkoutRecording?> recording = Rxn<WorkoutRecording>();

  /// True while the server holds an older copy than the phone.
  final RxBool notSaved = false.obs;

  /// True once the user kept the workout going after the still question, so
  /// every live screen stops asking. Cleared by the next [start].
  final RxBool stillDismissed = false.obs;

  WorkoutRecordingSeed? _seed;

  /// The current recording, or null before [start].
  WorkoutRecording? get current => recording.value;

  WorkoutSession? get session => recording.value?.session;

  /// The id the current workout is stored under, or null without a recording.
  String? get clientId => recording.value?.clientId;

  /// True when the newest fix is weaker than [weakAccuracyM].
  bool get weakFix {
    final value = current;
    if (value == null) return false;
    final accuracy = value.gpsAccuracyM;
    return accuracy != null && accuracy > weakAccuracyM;
  }

  /// True when no fix has arrived yet or the newest one is weak, so distance
  /// and pace have to come from steps.
  bool get needsSteps => (current?.findingGps ?? false) || weakFix;

  /// The distance the live screens draw: the steps estimate when [steps] is
  /// set, otherwise the fix's distance.
  int? distanceFor({required bool steps}) {
    final value = current;
    if (value == null) return null;
    return steps ? value.estimateDistanceM : value.session.distanceM;
  }

  /// The pace the live screens draw, on the same rule as [distanceFor].
  int? paceFor({required bool steps}) {
    final value = current;
    if (value == null) return null;
    return steps ? value.estimatePaceSecPerKm : value.session.paceSecPerKm;
  }

  /// Reads the capability fixture once.
  Future<void> load() async {
    if (_seed != null) return;
    _seed = WorkoutRecordingSeed.fromJson(
      await gatedCapability(_fixtures, capability),
    );
  }

  /// Attaches to the workout already running for [sportId], or starts one.
  ///
  /// The live pages and the capsule share one workout: reopening a live screen
  /// while a workout runs keeps its start time, laps, pauses and client id.
  Future<WorkoutRecording> startOrAttach(String sportId) async {
    final value = recording.value;
    if (value != null &&
        value.session.sportId == sportId &&
        value.session.state != WorkoutSessionState.finished) {
      return value;
    }
    return start(sportId);
  }

  /// Starts a workout for [sportId] from the fixture snapshot.
  Future<WorkoutRecording> start(String sportId) async {
    await load();
    final zones = await _hrZones.resolve();
    stillDismissed.value = false;
    notSaved.value = false;
    final seed = _seed!;
    final now = _now();
    final finding = seed.gps.finding;
    final elapsed = finding ? seed.gps.findingElapsedSec : seed.elapsedSec;
    final startedAt = now.subtract(Duration(seconds: elapsed));
    final accuracy = finding ? null : seed.gps.accuracyM;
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
      events: _seedEvents(seed, startedAt, elapsed),
      peakHrByRound: seed.peakHrByRound,
      effort: seed.effort,
      laps: finding ? const <WorkoutLap>[] : _seedLaps(seed, startedAt),
      gps: finding ? const <WorkoutTrackPoint>[] : _seedTrack(seed, startedAt),
    );
    final value = WorkoutRecording(
      session: session,
      zones: zones,
      gpsAccuracyM: accuracy,
      findingGps: finding,
      autoPauseAfter: Duration(seconds: seed.autoPauseAfterSec),
      stillSince: finding
          ? null
          : now.subtract(Duration(seconds: seed.stillSinceSec)),
      estimateDistanceM: seed.stepsEstimate.distanceM,
      estimatePaceSecPerKm: seed.stepsEstimate.paceSecPerKm,
      avgPaceSecPerKm: finding ? null : seed.avgPaceSecPerKm,
      avgBpm: finding ? seed.findingAvgHr : seed.avgHr,
      kcal: finding ? null : seed.kcal,
      startBpm: seed.startBpm,
      peakBpm: seed.peakBpm,
      zoneMinutes: seed.zoneMinutes,
      exercise: seed.exercise,
    );
    recording.value = value;
    return value;
  }

  /// Pauses a running workout. Returns the current recording unchanged when
  /// it is not recording.
  Future<WorkoutRecording?> pause() async {
    final value = recording.value;
    if (value == null) return null;
    final session = value.session;
    if (session.state != WorkoutSessionState.recording) return value;
    final now = _now();
    final elapsed = _elapsed(now, session);
    final next = session.copyWith(
      state: WorkoutSessionState.paused,
      elapsedSec: elapsed,
      pauses: [
        ...session.pauses,
        WorkoutPause(startedAt: now),
      ],
    );
    final emitted = _emit(value.copyWith(session: next));
    await push();
    return emitted;
  }

  /// Resumes a paused workout, closing its open pause.
  Future<WorkoutRecording?> resume() async {
    final value = recording.value;
    if (value == null) return null;
    final session = value.session;
    if (session.state != WorkoutSessionState.paused) return value;
    final now = _now();
    final pauses = [...session.pauses];
    if (pauses.isNotEmpty) {
      final last = pauses.removeLast();
      pauses.add(WorkoutPause(startedAt: last.startedAt, endedAt: now));
    }
    final resumed = session.copyWith(pauses: pauses);
    final next = resumed.copyWith(
      state: WorkoutSessionState.recording,
      elapsedSec: _elapsed(now, resumed),
    );
    final emitted = _emit(value.copyWith(session: next));
    await push();
    return emitted;
  }

  /// Marks a lap at the current distance.
  Future<WorkoutRecording?> lap() async {
    final value = recording.value;
    if (value == null) return null;
    final session = value.session;
    if (session.state != WorkoutSessionState.recording) return value;
    final now = _now();
    final lap = WorkoutLap(
      n: session.laps.length + 1,
      at: now,
      distanceM: session.distanceM,
    );
    final next = session.copyWith(
      laps: [...session.laps, lap],
      elapsedSec: _elapsed(now, session),
    );
    final emitted = _emit(value.copyWith(session: next));
    await push();
    return emitted;
  }

  /// The seconds the workout has run at [now], pauses excluded.
  int elapsedSecAt(DateTime now) {
    final value = current;
    if (value == null) return 0;
    return _elapsed(now, value.session);
  }

  /// True when the phone should ask whether the workout is still going: the
  /// recording runs, the phone has seen no movement for
  /// [WorkoutRecording.autoPauseAfter], and the question was not dismissed.
  bool asksStillAt(DateTime now) {
    final value = current;
    if (value == null) return false;
    if (stillDismissed.value) return false;
    if (value.session.state != WorkoutSessionState.recording) return false;
    final since = value.stillSince;
    if (since == null) return false;
    return now.difference(since) >= value.autoPauseAfter;
  }

  /// Keeps the workout going after the still question.
  void dismissStill() => stillDismissed.value = true;

  /// Ends the workout at the moment the phone last saw movement.
  Future<WorkoutRecording?> stopAtStill() => stop(at: current?.stillSince);

  /// Sets the plan the running session follows, keeping every live value.
  Future<WorkoutRecording?> setPlan(WorkoutSessionPlan? plan) async {
    final value = recording.value;
    if (value == null) return null;
    return _emit(value.copyWith(session: value.session.copyWith(plan: plan)));
  }

  /// Records one set, rep, round or period mark at [at], or now, and numbers
  /// it after the marks of the same kind.
  Future<WorkoutRecording?> mark(
    WorkoutEventType type, {
    int? reps,
    int? kg,
    int? durationSec,
    DateTime? at,
  }) async {
    final value = recording.value;
    if (value == null) return null;
    final session = value.session;
    if (session.state != WorkoutSessionState.recording) return value;
    final now = at ?? _now();
    final n = session.events.where((event) => event.type == type).length + 1;
    final event = WorkoutSessionEvent(
      type: type,
      n: n,
      at: now,
      reps: reps,
      kg: kg,
      durationSec: durationSec,
    );
    final next = session.copyWith(
      events: [...session.events, event],
      elapsedSec: _elapsed(now, session),
    );
    final emitted = _emit(value.copyWith(session: next));
    await push();
    return emitted;
  }

  /// Ends the workout at [at], or now, closing any open pause.
  Future<WorkoutRecording?> stop({DateTime? at}) async {
    final value = recording.value;
    if (value == null) return null;
    final session = value.session;
    if (session.state == WorkoutSessionState.finished) return value;
    final now = at ?? _now();
    final pauses = [...session.pauses];
    if (pauses.isNotEmpty && pauses.last.endedAt == null) {
      final last = pauses.removeLast();
      pauses.add(WorkoutPause(startedAt: last.startedAt, endedAt: now));
    }
    final stopped = session.copyWith(pauses: pauses);
    final next = stopped.copyWith(
      state: WorkoutSessionState.finished,
      endedAt: now,
      elapsedSec: _elapsed(now, stopped),
    );
    final emitted = _emit(value.copyWith(session: next));
    await push();
    return emitted;
  }

  /// Uploads the current session, keeping the workout's client id.
  ///
  /// Uploads run one at a time in call order. A failure flags [notSaved] and
  /// keeps the session so [retryUpload] sends the same id again.
  Future<void> push() async {
    final value = recording.value;
    if (value == null) return;
    final clientId = value.clientId;
    final session = value.session;
    await _uploadLock.synchronized(() async {
      try {
        await _uploader.upsert(clientId, session);
        notSaved.value = false;
      } catch (error) {
        notSaved.value = true;
        AppLogger.instance.log(
          'Live workout upload failed',
          tag: 'workouts',
          error: error,
        );
      }
    });
  }

  /// Sends the current session again after a failed upload.
  Future<void> retryUpload() => push();

  WorkoutRecording _emit(WorkoutRecording value) {
    recording.value = value;
    return value;
  }

  List<WorkoutSessionEvent> _seedEvents(
    WorkoutRecordingSeed seed,
    DateTime startedAt,
    int elapsed,
  ) => [
    for (final event in seed.events)
      if (event.atSec <= elapsed)
        WorkoutSessionEvent(
          type: event.type,
          n: event.n,
          at: startedAt.add(Duration(seconds: event.atSec)),
          reps: event.reps,
          kg: event.kg,
          durationSec: event.durationSec,
        ),
  ];

  List<WorkoutLap> _seedLaps(WorkoutRecordingSeed seed, DateTime startedAt) {
    final laps = <WorkoutLap>[];
    var at = startedAt;
    for (var index = 0; index < seed.laps.length; index++) {
      at = at.add(Duration(seconds: seed.laps[index].sec));
      laps.add(WorkoutLap(n: index + 1, at: at));
    }
    return laps;
  }

  List<WorkoutTrackPoint> _seedTrack(
    WorkoutRecordingSeed seed,
    DateTime startedAt,
  ) => [
    for (final point in seed.gps.track)
      WorkoutTrackPoint(
        at: startedAt.add(Duration(seconds: point.atSec)),
        lat: point.lat,
        lng: point.lng,
        accM: seed.gps.accuracyM,
      ),
  ];

  /// Time the workout has run at [now], pauses excluded.
  int _elapsed(DateTime now, WorkoutSession session) {
    final total = now.difference(session.startedAt).inSeconds;
    var paused = 0;
    for (final pause in session.pauses) {
      final end = pause.endedAt ?? now;
      if (pause.startedAt.isAfter(end)) continue;
      paused += end.difference(pause.startedAt).inSeconds;
    }
    return math.max(0, total - paused);
  }
}
