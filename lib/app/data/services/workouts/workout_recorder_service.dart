import 'dart:async';
import 'dart:math' as math;

import 'package:get/get.dart';
import 'package:synchronized/synchronized.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/core/utils/hr_zones.dart';
import 'package:heliolytics/app/core/utils/workout_hr_stats.dart';
import 'package:heliolytics/app/data/models/hr_zones.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_session_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_session_storage.dart';
import 'package:heliolytics/app/data/services/workouts/workout_sources.dart';
import 'package:heliolytics/app/data/services/workouts/workout_track_math.dart';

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
    this.zoneSeconds = const <int>[],
    this.outdoor = true,
    this.exercise,
    this.body,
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

  /// Exact seconds spent in zones 1 to 5, in order.
  final List<int> zoneSeconds;

  /// Whether the workout uses GPS outdoors; a GPS sport with this false
  /// records from steps only and never asks for location.
  final bool outdoor;

  /// The exercise the demo strength plan runs.
  final String? exercise;

  /// What the energy estimate knows about the person, read when the workout
  /// started; null when the profile lacks weight, sex or age.
  final WorkoutBody? body;

  /// The id the session is stored under on the server: the instant it started.
  String get clientId => 'w_${session.startedAt.millisecondsSinceEpoch}';

  WorkoutRecording copyWith({
    WorkoutSession? session,
    int? gpsAccuracyM,
    bool? findingGps,
    DateTime? stillSince,
    int? estimateDistanceM,
    int? estimatePaceSecPerKm,
    int? avgPaceSecPerKm,
  }) => WorkoutRecording(
    session: session ?? this.session,
    zones: zones,
    gpsAccuracyM: gpsAccuracyM ?? this.gpsAccuracyM,
    findingGps: findingGps ?? this.findingGps,
    autoPauseAfter: autoPauseAfter,
    stillSince: stillSince ?? this.stillSince,
    estimateDistanceM: estimateDistanceM ?? this.estimateDistanceM,
    estimatePaceSecPerKm:
        estimatePaceSecPerKm ?? this.estimatePaceSecPerKm,
    avgPaceSecPerKm: avgPaceSecPerKm ?? this.avgPaceSecPerKm,
    avgBpm: avgBpm,
    kcal: kcal,
    startBpm: startBpm,
    peakBpm: peakBpm,
    zoneMinutes: zoneMinutes,
    zoneSeconds: zoneSeconds,
    outdoor: outdoor,
    exercise: exercise,
    body: body,
  );

  /// A copy whose heart-rate figures are [stats].
  WorkoutRecording withStats(WorkoutHrStats stats) => WorkoutRecording(
    session: session,
    zones: zones,
    gpsAccuracyM: gpsAccuracyM,
    findingGps: findingGps,
    autoPauseAfter: autoPauseAfter,
    stillSince: stillSince,
    estimateDistanceM: estimateDistanceM,
    estimatePaceSecPerKm: estimatePaceSecPerKm,
    avgPaceSecPerKm: avgPaceSecPerKm,
    avgBpm: stats.avgBpm,
    kcal: stats.kcal,
    startBpm: stats.startBpm,
    peakBpm: stats.peakBpm,
    zoneMinutes: stats.zoneMinutes,
    zoneSeconds: stats.zoneSeconds,
    outdoor: outdoor,
    exercise: exercise,
    body: body,
  );

  /// Everything the phone must keep to restore this recording except the
  /// heart-rate readings and the figures worked out from them, which are
  /// stored apart and recomputed.
  Map<String, dynamic> toJson() => {
    'session': (session.toJson()..remove('hrSamples')),
    'zones': zones.toJson(),
    'body': ?body?.toJson(),
    'outdoor': outdoor,
    'gpsAccuracyM': ?gpsAccuracyM,
    'findingGps': findingGps,
    'autoPauseAfterSec': autoPauseAfter.inSeconds,
    'stillSince': ?stillSince?.toUtc().toIso8601String(),
    'estimateDistanceM': estimateDistanceM,
    'estimatePaceSecPerKm': estimatePaceSecPerKm,
    'avgPaceSecPerKm': ?avgPaceSecPerKm,
    'exercise': ?exercise,
  };

  /// Restores a recording from [toJson] and its stored [readings].
  factory WorkoutRecording.fromJson(
    Map<String, dynamic> json,
    List<WorkoutHrSample> readings,
  ) {
    final session = WorkoutSession.fromJson(
      Map<String, dynamic>.from(json['session'] as Map),
    );
    final body = json['body'];
    final stillSince = json['stillSince'];
    return WorkoutRecording(
      session: session.copyWith(hrSamples: readings),
      zones: HrZoneProfile.fromJson(
        Map<String, dynamic>.from(json['zones'] as Map),
      ),
      body: body == null
          ? null
          : WorkoutBody.fromJson(Map<String, dynamic>.from(body as Map)),
      outdoor: json['outdoor'] as bool? ?? true,
      gpsAccuracyM: json['gpsAccuracyM'] as int?,
      findingGps: json['findingGps'] as bool,
      autoPauseAfter: Duration(seconds: json['autoPauseAfterSec'] as int),
      stillSince: stillSince == null
          ? null
          : DateTime.parse(stillSince as String).toUtc(),
      estimateDistanceM: json['estimateDistanceM'] as int,
      estimatePaceSecPerKm: json['estimatePaceSecPerKm'] as int,
      avgPaceSecPerKm: json['avgPaceSecPerKm'] as int?,
      avgBpm: null,
      kcal: null,
      exercise: json['exercise'] as String?,
    );
  }
}

/// Runs the phone side of a live workout: start, pause, resume, lap and stop,
/// and the readings they carry.
///
/// The heart rate comes from the strap: one valid reading a second (30 to 230
/// bpm) while the workout records, none while it is paused. The peak, average,
/// zone time and energy are worked out from those readings. The workout is
/// kept on the phone on every change, restored after the app is killed, and
/// uploaded under one client id until the server has the newest copy.
///
/// GPS fixes come from [WorkoutPositionSource] and step counts from
/// [WorkoutStepSource], so tests feed fake streams and the phone runs
/// `geolocator` and `pedometer`. A GPS sport starts finding a fix; fixes
/// weaker than [weakAccuracyM] are ignored and distance and pace fall back to
/// the steps estimate. Location permission is asked only when a GPS sport
/// starts, and a denial leaves the workout on the steps estimate.
class WorkoutRecorderService extends GetxService {
  WorkoutRecorderService({
    required WorkoutSessionService uploader,
    required HrZonesService hrZones,
    WorkoutSessionStorage? storage,
    LiveHrService? liveHr,
    ProfileService? profile,
    ConnectivityState? connectivity,
    WorkoutPositionSource? positionSource,
    WorkoutStepSource? stepSource,
    ActivitiesService? activities,
    DateTime Function()? now,
  }) : _uploader = uploader,
       _hrZones = hrZones,
       _storage = storage,
       _liveHr = liveHr,
       _profile = profile,
       _connectivity = connectivity,
       _positionSource = positionSource ?? GeolocatorWorkoutPositionSource(),
       _stepSource = stepSource ?? PedometerWorkoutStepSource(),
       _activities = activities,
       _now = now ?? DateTime.now;

  /// A GPS fix worse than this many metres is weak, so distance and pace come
  /// from steps instead.
  static const int weakAccuracyM = WorkoutTrackMath.weakAccuracyM;

  /// How long without movement the phone waits before asking whether the
  /// workout is still going.
  static const Duration defaultAutoPauseAfter = Duration(minutes: 8);

  final WorkoutSessionService _uploader;
  final HrZonesService _hrZones;
  final WorkoutSessionStorage? _storage;
  final LiveHrService? _liveHr;
  final ProfileService? _profile;
  final ConnectivityState? _connectivity;
  final WorkoutPositionSource _positionSource;
  final WorkoutStepSource _stepSource;
  final ActivitiesService? _activities;
  final DateTime Function() _now;
  WorkoutTrackEngine _track = WorkoutTrackEngine();
  WorkoutStepCounter _stepCounter = WorkoutStepCounter();
  StreamSubscription<WorkoutPosition>? _positionSub;
  StreamSubscription<int>? _stepSub;
  int _sensorGeneration = 0;
  String? _activeClientId;
  int? _latestHr;
  int _persistedSteps = -1;

  /// Serialises uploads so they reach the server in the order they were made.
  final Lock _uploadLock = Lock();

  final Rx<WorkoutRecording?> recording = Rxn<WorkoutRecording>();

  /// True while the server holds an older copy than the phone.
  final RxBool notSaved = false.obs;

  /// True once the user kept the workout going after the still question, so
  /// every live screen stops asking. Cleared by the next [start].
  final RxBool stillDismissed = false.obs;

  Worker? _liveWorker;
  Worker? _connectivityWorker;

  /// Moves on every change to the recording; an upload that finished for an
  /// older revision does not mark the newer copy as sent.
  int _revision = 0;
  int _uploadedRevision = 0;

  @override
  void onInit() {
    super.onInit();
    final liveHr = _liveHr;
    if (liveHr != null) _liveWorker = ever(liveHr.state, _onLiveHr);
    final connectivity = _connectivity;
    if (connectivity != null) {
      _connectivityWorker = ever(connectivity.offline, (offline) {
        if (!offline) unawaited(retryPending());
      });
    }
  }

  @override
  void onClose() {
    unawaited(_stopSensors());
    _liveWorker?.dispose();
    _connectivityWorker?.dispose();
    super.onClose();
  }

  /// True while a workout is recording or paused.
  bool get isRunning {
    final state = recording.value?.session.state;
    return state != null && state != WorkoutSessionState.finished;
  }

  /// The current recording, or null before [start].
  WorkoutRecording? get current => recording.value;

  /// The phone's copy of the workout stored under [clientId]: the current
  /// recording while it is that workout, else the copy kept in storage. Null
  /// when the phone holds neither.
  WorkoutRecording? localRecording(String clientId) {
    final value = recording.value;
    if (value != null && value.clientId == clientId) return value;
    return _readStored(clientId);
  }

  /// Deletes the phone's copy of [clientId], in memory and storage. Used
  /// when someone deletes a workout the server has not saved yet.
  Future<void> discard(String clientId) async {
    final value = recording.value;
    if (value != null && value.clientId == clientId) {
      await _stopSensors();
      recording.value = null;
      _activeClientId = null;
      notSaved.value = false;
      stillDismissed.value = false;
      unawaited(_liveHr?.stopMonitoring());
    }
    await _storage?.delete(clientId);
  }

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

  /// Attaches to the workout already running for [sportId], or starts one.
  ///
  /// The live pages and the capsule share one workout: reopening a live screen
  /// while a workout runs keeps its start time, laps, pauses and client id.
  Future<WorkoutRecording> startOrAttach(
    String sportId, {
    bool outdoor = true,
  }) async {
    final value = recording.value;
    if (value != null &&
        value.session.sportId == sportId &&
        value.outdoor == outdoor &&
        value.session.state != WorkoutSessionState.finished) {
      return value;
    }
    return start(sportId, outdoor: outdoor);
  }

  /// Starts a workout for [sportId].
  ///
  /// The maximum heart rate and zone starts are resolved now and stay the same
  /// for the whole workout. A GPS sport with [outdoor] asks for location once
  /// and starts finding a fix; a denial keeps the workout on the steps
  /// estimate. A GPS sport with [outdoor] false records steps only and never
  /// asks for location.
  Future<WorkoutRecording> start(
    String sportId, {
    bool outdoor = true,
  }) async {
    final value = await _empty(sportId, outdoor: outdoor);
    final gps = (sportById(sportId)?.gps ?? false) && outdoor;
    return _begin(value, gps: gps);
  }

  /// True when this recording should use GPS: a GPS sport recorded outdoors.
  bool _usesGps(WorkoutRecording value) =>
      value.outdoor && (sportById(value.session.sportId)?.gps ?? false);

  Future<WorkoutRecording> _begin(
    WorkoutRecording value, {
    required bool gps,
  }) async {
    await _stopSensors();
    _track = WorkoutTrackEngine();
    _stepCounter = WorkoutStepCounter();
    _latestHr = null;
    _persistedSteps = -1;
    stillDismissed.value = false;
    notSaved.value = false;
    _revision = 0;
    _uploadedRevision = 0;
    _activeClientId = value.clientId;
    var next = gps ? value.copyWith(findingGps: true) : value;
    recording.value = next;
    if (gps) {
      final allowed = await _ensureGpsPermission();
      if (!allowed) {
        _track.setFinding(false);
        next = next.copyWith(findingGps: false, gpsAccuracyM: null);
        recording.value = next;
      } else {
        _listenPositions();
      }
    }
    await _listenSteps();
    await _storage?.setActive(next.clientId);
    _persistMeta(recording.value ?? next);
    _ensureMonitoring();
    return recording.value ?? next;
  }

  Future<WorkoutRecording> _empty(
    String sportId, {
    required bool outdoor,
  }) async {
    final zones = await _hrZones.resolve();
    final body = await _readBody();
    final session = WorkoutSession(
      sportId: sportId,
      sportFamily: WorkoutSportFamily.forSport(
        sportById(sportId)?.family ?? SportFamily.other,
      ),
      state: WorkoutSessionState.recording,
      startedAt: _now(),
      elapsedSec: 0,
    );
    return WorkoutRecording(
      session: session,
      zones: zones,
      body: body,
      outdoor: outdoor,
      gpsAccuracyM: null,
      findingGps: false,
      autoPauseAfter: defaultAutoPauseAfter,
      stillSince: null,
      estimateDistanceM: 0,
      estimatePaceSecPerKm: 0,
      avgPaceSecPerKm: null,
      avgBpm: null,
      kcal: null,
      zoneMinutes: const [0, 0, 0, 0, 0],
    );
  }

  Future<bool> _ensureGpsPermission() async {
    try {
      return await _positionSource.ensurePermission();
    } catch (error) {
      AppLogger.instance.log(
        'Workout location permission failed',
        tag: 'workouts',
        error: error,
      );
      return false;
    }
  }

  void _listenPositions() {
    final clientId = _activeClientId;
    if (clientId == null || _positionSub != null) return;
    final generation = _sensorGeneration;
    try {
      _positionSub = _positionSource.positions().listen(
        (position) => unawaited(_onPosition(position, generation, clientId)),
        onError: (Object error, StackTrace stack) {
          AppLogger.instance.log(
            'Workout location stream failed',
            tag: 'workouts',
            error: error,
          );
        },
      );
    } catch (error) {
      AppLogger.instance.log(
        'Workout location stream failed',
        tag: 'workouts',
        error: error,
      );
      _positionSub = null;
    }
  }

  Future<void> _listenSteps() async {
    final clientId = _activeClientId;
    if (clientId == null || _stepSub != null) return;
    bool allowed;
    try {
      allowed = await _stepSource.ensurePermission();
    } catch (error) {
      AppLogger.instance.log(
        'Workout steps permission failed',
        tag: 'workouts',
        error: error,
      );
      allowed = false;
    }
    if (!allowed || _activeClientId != clientId || _stepSub != null) return;
    final generation = _sensorGeneration;
    try {
      _stepSub = _stepSource.steps().listen(
        (total) => _onStep(total, generation, clientId),
        onError: (Object error, StackTrace stack) {
          AppLogger.instance.log(
            'Workout steps stream failed',
            tag: 'workouts',
            error: error,
          );
        },
      );
    } catch (error) {
      AppLogger.instance.log(
        'Workout steps stream failed',
        tag: 'workouts',
        error: error,
      );
      _stepSub = null;
    }
  }

  Future<void> _stopSensors() async {
    _sensorGeneration++;
    final position = _positionSub;
    _positionSub = null;
    final steps = _stepSub;
    _stepSub = null;
    await position?.cancel();
    await steps?.cancel();
    try {
      await _positionSource.stop();
    } catch (_) {}
    try {
      await _stepSource.stop();
    } catch (_) {}
  }

  Future<void> _pauseSensors() async {
    await _stopSensors();
    _stepCounter.resetBaseline();
  }

  Future<void> _resumeSensors() async {
    final value = recording.value;
    if (value == null || !isRunning) return;
    if (value.session.state != WorkoutSessionState.recording) return;
    _activeClientId = value.clientId;
    if (_usesGps(value)) {
      final allowed = await _ensureGpsPermission();
      if (!allowed || recording.value?.clientId != value.clientId) return;
      if (value.session.gps.isEmpty && value.gpsAccuracyM == null) {
        _track.setFinding(true);
        final next = value.copyWith(findingGps: true);
        recording.value = next;
        _persistMeta(next);
      }
      _listenPositions();
    }
    await _listenSteps();
  }

  /// Starts GPS tracking after the user grants location permission.
  Future<void> startGpsTracking() async {
    final value = recording.value;
    if (value == null || !isRunning) return;
    if (!_usesGps(value)) return;
    _activeClientId = value.clientId;
    final allowed = await _ensureGpsPermission();
    if (!allowed || recording.value?.clientId != value.clientId) return;
    if (value.session.gps.isEmpty && value.gpsAccuracyM == null) {
      _track.setFinding(true);
      final next = value.copyWith(findingGps: true);
      recording.value = next;
      _persistMeta(next);
    }
    _listenPositions();
  }

  Future<void> _onPosition(
    WorkoutPosition position,
    int generation,
    String clientId,
  ) async {
    final value = recording.value;
    if (value == null ||
        value.clientId != clientId ||
        generation != _sensorGeneration) {
      return;
    }
    final session = value.session;
    if (session.state != WorkoutSessionState.recording) return;
    if (!_usesGps(value)) return;
    if (position.at.isBefore(session.startedAt)) return;
    final elapsed = _elapsed(position.at, session);
    final update = _track.add(position, elapsedSec: elapsed, hr: _latestHr);
    final points = update.point == null
        ? session.gps
        : [...session.gps, update.point!];
    final nextSession = session.copyWith(
      gps: points,
      distanceM: update.valid ? update.distanceM : session.distanceM,
      paceSecPerKm: update.valid
          ? (update.paceSecPerKm ?? session.paceSecPerKm)
          : session.paceSecPerKm,
    );
    final avgPace = update.valid
        ? WorkoutTrackMath.paceSecPerKm(
            distanceM: update.distanceM,
            elapsedSec: elapsed,
          )
        : null;
    final next = value.copyWith(
      session: nextSession,
      gpsAccuracyM: update.accuracyM,
      findingGps: update.findingGps,
      stillSince: update.stillSince,
      avgPaceSecPerKm: avgPace ?? value.avgPaceSecPerKm,
    );
    if (update.moved) stillDismissed.value = false;
    recording.value = next;
    _revision++;
    _persistMeta(next);
  }

  void _onStep(int total, int generation, String clientId) {
    final value = recording.value;
    if (value == null ||
        value.clientId != clientId ||
        generation != _sensorGeneration) {
      return;
    }
    final session = value.session;
    if (session.state != WorkoutSessionState.recording) return;
    final steps = _stepCounter.add(total);
    if (steps == session.steps) return;
    final elapsed = _elapsed(_now(), session);
    final distance = WorkoutTrackMath.stepsDistanceM(steps);
    final pace = WorkoutTrackMath.stepsPaceSecPerKm(
      steps: steps,
      elapsedSec: elapsed,
    );
    final usesGps = _usesGps(value);
    final nextSession = session.copyWith(
      steps: steps,
      distanceM: usesGps ? session.distanceM : distance,
      paceSecPerKm: usesGps || pace == 0 ? session.paceSecPerKm : pace,
    );
    final next = value.copyWith(
      session: nextSession,
      estimateDistanceM: distance,
      estimatePaceSecPerKm: pace,
      avgPaceSecPerKm: usesGps || pace == 0 ? value.avgPaceSecPerKm : pace,
    );
    recording.value = next;
    _revision++;
    if (steps != _persistedSteps) {
      _persistedSteps = steps;
      _persistMeta(next);
    }
  }

  /// What the energy estimate needs, from the profile; null when the profile
  /// has no weight, sex or valid age, or cannot be read.
  Future<WorkoutBody?> _readBody() async {
    final profile = _profile;
    if (profile == null) return null;
    try {
      final details = await profile.fetchProfile();
      final weight = details.weightKg;
      final birthDate = details.birthDate;
      final sex = details.sex;
      if (weight == null || birthDate == null) return null;
      if (sex != UserProfile.male && sex != UserProfile.female) return null;
      final age = ageOn(birthDate, today: _now());
      if (age < 10 || age > 100) return null;
      return WorkoutBody(
        weightKg: weight,
        ageYears: age,
        male: sex == UserProfile.male,
      );
    } catch (error) {
      AppLogger.instance.log(
        'Workout profile read failed',
        tag: 'workouts',
        error: error,
      );
      return null;
    }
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
    await _pauseSensors();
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
    _track.markMoved(now);
    final emitted = _emit(
      value.copyWith(session: next, stillSince: now),
    );
    await push();
    await _resumeSensors();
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

  /// The seconds the workout has run at [now], pauses excluded. A finished
  /// workout keeps the time it ended with.
  int elapsedSecAt(DateTime now) {
    final value = current;
    if (value == null) return 0;
    final session = value.session;
    if (session.state == WorkoutSessionState.finished) {
      return session.elapsedSec ?? 0;
    }
    return _elapsed(now, session);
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
    final stopping = _stopSensors();
    _activeClientId = null;
    await _storage?.setActive(null);
    unawaited(_liveHr?.stopMonitoring());
    await push();
    await stopping;
    return emitted;
  }

  /// Uploads the current session, keeping the workout's client id.
  ///
  /// Uploads run one at a time in call order, and repeating the client id
  /// overwrites the server's copy, so a retry never makes a second workout. A
  /// failure flags [notSaved] and keeps the session so [retryUpload] sends the
  /// same id again. The server's workout id from the reply is kept.
  Future<void> push() async {
    final value = recording.value;
    if (value == null) return;
    await _upload(value.clientId, value.session, _revision, current: true);
  }

  /// Sends the current session again after a failed upload.
  Future<void> retryUpload() => push();

  /// Restores the workout that was running when the app was killed and sends
  /// every workout the server does not have yet. Call it once at startup.
  Future<void> restore() async {
    final storage = _storage;
    if (storage != null && recording.value == null) {
      final active = storage.readActive();
      if (active != null) {
        final restored = _readStored(active);
        if (restored == null) {
          await storage.delete(active);
        } else {
          recording.value = restored;
          _activeClientId = restored.clientId;
          _track = WorkoutTrackEngine()
            ..restore(
              route: restored.session.gps,
              findingGps: restored.findingGps,
              accuracyM: restored.gpsAccuracyM,
              stillSince: restored.stillSince,
              distanceM: restored.session.distanceM,
            );
          _stepCounter = WorkoutStepCounter()
            ..restore(restored.session.steps ?? 0);
          final samples = restored.session.hrSamples;
          _latestHr = samples.isEmpty ? null : samples.last.hr;
          if (restored.session.state == WorkoutSessionState.recording) {
            await _resumeSensors();
          }
          _ensureMonitoring();
        }
      }
    }
    await retryPending();
  }

  /// Sends the workouts the server does not have the newest copy of: older
  /// ones kept on the phone first, then the current one. Runs at startup and
  /// when the phone reaches the server again.
  Future<void> retryPending() async {
    final storage = _storage;
    final current = clientId;
    if (storage != null) {
      final unsent = <(String, WorkoutRecording)>[];
      for (final id in storage.clientIds()) {
        if (id == current || id == storage.readActive()) continue;
        final stored = storage.readMeta(id)?['needsUpload'] == true
            ? _readStored(id)
            : null;
        if (stored == null) {
          await storage.delete(id);
        } else {
          unsent.add((id, stored));
        }
      }
      unsent.sort(
        (a, b) => a.$2.session.startedAt.compareTo(b.$2.session.startedAt),
      );
      for (final (id, stored) in unsent) {
        await _upload(id, stored.session, 0, current: false);
      }
    }
    await push();
  }

  Future<void> _upload(
    String clientId,
    WorkoutSession session,
    int revision, {
    required bool current,
  }) => _uploadLock.synchronized(() async {
    try {
      final stored = await _uploader.upsert(clientId, session);
      _activities?.markChanged(dayKeyFor(istWallClock(session.startedAt)));
      if (current) {
        notSaved.value = false;
        _uploadedRevision = math.max(_uploadedRevision, revision);
        _keepServerId(clientId, stored.id);
      }
      await _afterUpload(clientId, session, current: current);
    } catch (error) {
      if (current) notSaved.value = true;
      AppLogger.instance.log(
        'Live workout upload failed',
        tag: 'workouts',
        error: error,
      );
    }
  });

  /// Updates the stored copy after the server took [session]: a finished or
  /// older workout the server has is no longer kept, and the running one is
  /// marked sent unless it changed during the upload.
  Future<void> _afterUpload(
    String clientId,
    WorkoutSession session, {
    required bool current,
  }) async {
    final storage = _storage;
    if (storage == null) return;
    if (!current || session.state == WorkoutSessionState.finished) {
      await storage.delete(clientId);
      return;
    }
    final value = recording.value;
    if (value != null && value.clientId == clientId) _persistMeta(value);
  }

  /// Keeps the server's workout id on the current recording.
  void _keepServerId(String clientId, String? serverId) {
    final value = recording.value;
    if (serverId == null || value == null || value.clientId != clientId) return;
    if (value.session.id == serverId) return;
    recording.value = value.copyWith(
      session: value.session.copyWith(id: serverId),
    );
  }

  /// Adds one strap reading to the workout.
  ///
  /// A reading counts only while the workout records (not paused or
  /// finished), when it is a valid heart rate (30 to 230 bpm), and when it
  /// falls in a later whole second than the last one kept, so there is at most
  /// one a second and none twice.
  Future<void> recordHrSample(DateTime at, int bpm) async {
    final value = recording.value;
    if (value == null) return;
    final session = value.session;
    if (session.state != WorkoutSessionState.recording) return;
    if (!isValidBpm(bpm)) return;
    final second = DateTime.fromMillisecondsSinceEpoch(
      at.millisecondsSinceEpoch ~/ 1000 * 1000,
      isUtc: true,
    );
    if (second.isBefore(session.startedAt)) return;
    final last = session.hrSamples.isEmpty ? null : session.hrSamples.last;
    if (last != null && !second.isAfter(last.at)) return;
    _latestHr = bpm;
    final readings = [
      ...session.hrSamples,
      WorkoutHrSample(at: second, hr: bpm),
    ];
    final next = _withStats(
      value.copyWith(session: session.copyWith(hrSamples: readings)),
    );
    recording.value = next;
    _revision++;
    final chunk = (readings.length - 1) ~/ WorkoutSessionStorage.chunkSize;
    unawaited(
      _storage?.saveSamples(next.clientId, chunk, [
        for (final reading in readings.skip(
          chunk * WorkoutSessionStorage.chunkSize,
        ))
          reading.toJson(),
      ]),
    );
  }

  void _onLiveHr(LiveHrState state) {
    final bpm = state.bpm;
    final at = state.sampledAt;
    if (state.isLive && bpm != null && at != null) {
      unawaited(recordHrSample(at, bpm));
      return;
    }
    // Something else stopped the strap run, for example the Ready page
    // closing: a running workout needs it again. A failed start or a lost
    // link carries a message and is left alone.
    if (state.phase == LiveHrPhase.idle && state.errorMessage == null) {
      _ensureMonitoring();
    }
  }

  /// Keeps the strap heart rate running for as long as a workout does.
  void _ensureMonitoring() {
    final liveHr = _liveHr;
    if (liveHr == null || !isRunning) return;
    unawaited(
      liveHr.startMonitoring().catchError((Object error) {
        AppLogger.instance.log(
          'Workout heart rate failed to start',
          tag: 'workouts',
          error: error,
        );
      }),
    );
  }

  WorkoutRecording _withStats(WorkoutRecording value) => value.withStats(
    WorkoutHrStats.from(
      samples: value.session.hrSamples,
      zones: value.zones.model,
      pauses: value.session.pauses,
      endedAt: value.session.endedAt,
      body: value.body,
    ),
  );

  WorkoutRecording _emit(WorkoutRecording value) {
    final next = value.session.hrSamples.isEmpty ? value : _withStats(value);
    recording.value = next;
    _revision++;
    _persistMeta(next);
    return next;
  }

  void _persistMeta(WorkoutRecording value) {
    unawaited(
      _storage?.saveMeta(value.clientId, {
        ...value.toJson(),
        'needsUpload': _revision > _uploadedRevision,
      }),
    );
  }

  WorkoutRecording? _readStored(String id) {
    final storage = _storage;
    final meta = storage?.readMeta(id);
    if (storage == null || meta == null) return null;
    try {
      final readings = [
        for (final json in storage.readSamples(id))
          WorkoutHrSample.fromJson(json),
      ];
      return _withStats(WorkoutRecording.fromJson(meta, readings));
    } catch (error) {
      AppLogger.instance.log(
        'Stored workout unreadable',
        tag: 'workouts',
        error: error,
      );
      return null;
    }
  }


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
