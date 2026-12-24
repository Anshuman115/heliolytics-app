import 'dart:async';
import 'dart:math' as math;

import 'package:get/get.dart';
import 'package:synchronized/synchronized.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/hr_zones.dart';
import 'package:heliolytics/core/utils/workout_hr_stats.dart';
import 'package:heliolytics/data/models/hr_zones.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/data/services/workouts/workout_session_service.dart';
import 'package:heliolytics/data/services/workouts/workout_session_storage.dart';
import 'package:heliolytics/data/services/workouts/workout_sources.dart';
import 'package:heliolytics/data/services/workouts/workout_track_math.dart';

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
    this.peakBpm,
    this.zoneMinutes = const <int>[],
    this.zoneSeconds = const <int>[],
    this.outdoor = true,
    this.body,
  });

  final WorkoutSession session;

  /// The maximum heart rate, zone starts and revision read when the workout
  /// started. They stay the same for the whole workout, whatever the profile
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

  /// The workout's peak heart rate so far.
  final int? peakBpm;

  /// Minutes spent in zones 1 to 5, in order.
  final List<int> zoneMinutes;

  /// Exact seconds spent in zones 1 to 5, in order.
  final List<int> zoneSeconds;

  /// Whether the workout uses GPS outdoors; a GPS sport with this false
  /// records from steps only and never asks for location.
  final bool outdoor;

  /// What the energy estimate knows about the person, read when the workout
  /// started; null when the profile lacks weight, sex or age.
  final WorkoutBody? body;

  /// The id the session is stored under on the server: the instant it started.
  String get clientId => 'w_${session.startedAt.millisecondsSinceEpoch}';

  WorkoutRecording copyWith({
    WorkoutSession? session,
    HrZoneProfile? zones,
    WorkoutBody? body,
    int? gpsAccuracyM,
    bool? findingGps,
    DateTime? stillSince,
    int? estimateDistanceM,
    int? estimatePaceSecPerKm,
    int? avgPaceSecPerKm,
  }) => WorkoutRecording(
    session: session ?? this.session,
    zones: zones ?? this.zones,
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
    peakBpm: peakBpm,
    zoneMinutes: zoneMinutes,
    zoneSeconds: zoneSeconds,
    outdoor: outdoor,
    body: body ?? this.body,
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
    peakBpm: stats.peakBpm,
    zoneMinutes: stats.zoneMinutes,
    zoneSeconds: stats.zoneSeconds,
    outdoor: outdoor,
    body: body,
  );

  /// Everything the phone must keep to restore this recording except the
  /// heart-rate readings, the route and the figures worked out from them,
  /// which are stored apart and recomputed.
  Map<String, dynamic> toJson() => {
    'session': (session.toJson()
      ..remove('hrSamples')
      ..remove('gps')),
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
  };

  /// Restores a recording from [toJson] and its stored [readings] and [route].
  factory WorkoutRecording.fromJson(
    Map<String, dynamic> json,
    List<WorkoutHrSample> readings,
    List<WorkoutTrackPoint> route,
  ) {
    final session = WorkoutSession.fromJson(
      Map<String, dynamic>.from(json['session'] as Map),
    );
    final body = json['body'];
    final stillSince = json['stillSince'];
    return WorkoutRecording(
      session: session.copyWith(
        hrSamples: readings,
        gps: route.isEmpty ? null : route,
      ),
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
    );
  }
}

/// Runs the phone side of a live workout: start, pause, resume and stop, and
/// the readings they carry.
///
/// Every action changes the workout on the phone at once. Nothing the user
/// taps waits for the network: the profile is read, and the workout uploaded,
/// in the background.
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
/// starts, by the pages that start one, and a denial leaves the workout on the
/// steps estimate.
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
    Future<void> Function(bool active)? keepRunning,
    DateTime Function()? now,
  }) : _keepRunning = keepRunning,
       _uploader = uploader,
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

  /// How long to wait before each try to get the strap heart rate back after
  /// a dropout. The last wait repeats for as long as the workout runs.
  static const List<Duration> reconnectWaits = [
    Duration(seconds: 5),
    Duration(seconds: 10),
    Duration(seconds: 20),
    Duration(seconds: 30),
  ];

  final WorkoutSessionService _uploader;
  final HrZonesService _hrZones;
  final WorkoutSessionStorage? _storage;
  final LiveHrService? _liveHr;
  final ProfileService? _profile;
  final ConnectivityState? _connectivity;
  final WorkoutPositionSource _positionSource;
  final WorkoutStepSource _stepSource;
  final ActivitiesService? _activities;
  final Future<void> Function(bool active)? _keepRunning;
  final DateTime Function() _now;

  /// What [_keepRunning] was last told.
  bool _keptRunning = false;
  Worker? _keepRunningWorker;
  WorkoutTrackEngine _track = WorkoutTrackEngine();
  WorkoutStepCounter _stepCounter = WorkoutStepCounter();
  StreamSubscription<WorkoutPosition>? _positionSub;
  StreamSubscription<void>? _turnedOnSub;
  StreamSubscription<int>? _stepSub;
  int _sensorGeneration = 0;

  /// The step count at the last good fix. Steps after it are the ground GPS
  /// has not measured.
  int _stepsAtFix = 0;
  String? _activeClientId;
  int? _latestHr;
  int _persistedSteps = -1;

  /// Serialises uploads so they reach the server in the order they were made.
  final Lock _uploadLock = Lock();

  /// Keeps one [retryPending] pass running at a time.
  final Lock _retryLock = Lock();

  final Rx<WorkoutRecording?> recording = Rxn<WorkoutRecording>();

  /// True while the server holds an older copy than the phone.
  final RxBool notSaved = false.obs;

  /// True while a retry the user asked for is uploading.
  final RxBool retrying = false.obs;

  /// Why the newest [retryUpload] failed; null while one runs and once one
  /// lands.
  final Rxn<Object> retryError = Rxn<Object>();
  Object? _uploadError;

  /// True after the GPS stream failed, as when the phone's Location is turned
  /// off. The next [startGpsTracking] opens a new stream.
  final RxBool positionFailed = false.obs;

  /// True once the user kept the workout going after the still question, so
  /// every live screen stops asking. Cleared by the next [start].
  final RxBool stillDismissed = false.obs;

  /// The newest finished workout the server has stored, with the id it gave.
  /// The summary moves from the phone's copy to the server's on this.
  final Rxn<({String clientId, String serverId})> landed =
      Rxn<({String clientId, String serverId})>();

  Worker? _liveWorker;
  Worker? _connectivityWorker;
  StreamSubscription<void>? _regained;
  Timer? _reconnect;
  int _reconnectTries = 0;

  /// The newest [start], done once its sensors run.
  Future<WorkoutRecording>? _starting;

  /// Moves on every change to the recording; an upload that finished for an
  /// older revision does not mark the newer copy as sent.
  int _revision = 0;
  int _uploadedRevision = 0;

  @override
  void onInit() {
    _keepRunningWorker = ever(recording, _tellKeepRunning);
    super.onInit();
    final liveHr = _liveHr;
    if (liveHr != null) _liveWorker = ever(liveHr.state, _onLiveHr);
    final connectivity = _connectivity;
    if (connectivity != null) {
      _connectivityWorker = ever(connectivity.offline, (offline) {
        if (!offline) unawaited(retryPending());
      });
      _regained = connectivity.connectionRegained.listen(
        (_) => unawaited(retryPending()),
      );
    }
  }

  @override
  void onClose() {
    unawaited(_stopSensors());
    _cancelReconnect();
    _keepRunningWorker?.dispose();
    _liveWorker?.dispose();
    _connectivityWorker?.dispose();
    unawaited(_regained?.cancel());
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

  void _tellKeepRunning(WorkoutRecording? value) {
    final keepRunning = _keepRunning;
    final active =
        value != null && value.session.state != WorkoutSessionState.finished;
    if (keepRunning == null || active == _keptRunning) return;
    _keptRunning = active;
    unawaited(keepRunning(active));
  }

  /// Deletes the phone's copy of [clientId], in memory and storage. Used
  /// when someone deletes a workout the server has not saved yet.
  Future<void> discard(String clientId) async {
    final value = recording.value;
    if (value != null && value.clientId == clientId) {
      _cancelReconnect();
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

  /// How long without movement before the route's pace is an old one.
  static const Duration paceHold = Duration(seconds: 15);

  /// The pace the live screens draw, on the same rule as [distanceFor]; null
  /// once the route has stood still for [paceHold].
  int? paceFor({required bool steps}) {
    final value = current;
    if (value == null) return null;
    final still = value.stillSince;
    if (!steps && still != null && _now().difference(still) >= paceHold) {
      return null;
    }
    final pace = steps
        ? value.estimatePaceSecPerKm
        : value.session.paceSecPerKm;
    // Slower than an hour per kilometre is standing around, not a pace.
    return pace == null || pace <= 0 || pace >= Duration.secondsPerHour
        ? null
        : pace;
  }

  /// Attaches to the workout already running for [sportId], or starts one.
  ///
  /// The live pages and the capsule share one workout: reopening a live screen
  /// while a workout runs keeps its start time, pauses and client id.
  Future<WorkoutRecording> startOrAttach(
    String sportId, {
    bool outdoor = true,
  }) async {
    final value = recording.value;
    if (value != null && isRunning && value.session.sportId == sportId) {
      // A start may still be waiting on a permission prompt.
      await _starting;
      return recording.value ?? value;
    }
    return start(sportId, outdoor: outdoor);
  }

  /// Starts a workout for [sportId].
  ///
  /// The workout is recording before this first waits for anything: it opens on
  /// the zones already on the phone, and [_readProfile] replaces them once when
  /// the profile arrives. A GPS sport with [outdoor] that may use location
  /// starts finding a fix; without it the workout stays on the steps estimate. A
  /// GPS sport with [outdoor] false records steps only and never asks for
  /// location. A workout still running is ended first, so it is kept.
  Future<WorkoutRecording> start(String sportId, {bool outdoor = true}) =>
      _starting = _start(sportId, outdoor: outdoor);

  Future<WorkoutRecording> _start(
    String sportId, {
    required bool outdoor,
  }) async {
    if (isRunning) unawaited(stop());
    final stopping = _stopSensors();
    _cancelReconnect();
    _track = _trackFor(sportId);
    _stepCounter = WorkoutStepCounter();
    _latestHr = null;
    _stepsAtFix = 0;
    _persistedSteps = -1;
    stillDismissed.value = false;
    notSaved.value = false;
    // A new workout is unsent until the server takes it.
    _revision = 1;
    _uploadedRevision = 0;
    final value = _empty(sportId, outdoor: outdoor);
    final id = value.clientId;
    _activeClientId = id;
    recording.value = value;
    _liveHr?.endOwnerHold();
    _ensureMonitoring();
    unawaited(_readProfile(id));
    await _storage?.setActive(id);
    _persistMeta(recording.value ?? value);
    await stopping;
    await _startSensors(id);
    return recording.value ?? value;
  }

  static WorkoutTrackEngine _trackFor(String sportId) =>
      WorkoutTrackEngine(maxSpeedMps: WorkoutTrackMath.maxSpeedMps(sportId));

  /// True when this recording should use GPS: a GPS sport recorded outdoors.
  bool _usesGps(WorkoutRecording value) =>
      value.outdoor && (sportById(value.session.sportId)?.gps ?? false);

  /// True while [clientId] is the current workout and it is recording.
  bool _isRecording(String clientId) {
    final value = recording.value;
    return value != null &&
        value.clientId == clientId &&
        value.session.state == WorkoutSessionState.recording;
  }

  /// Reads the zones and the body for the workout that just started, and
  /// puts them on it if it still runs.
  Future<void> _readProfile(String clientId) async {
    final (zones, body) = await (_readZones(), _readBody()).wait;
    final value = recording.value;
    if (value == null || value.clientId != clientId || !isRunning) return;
    _emit(value.copyWith(zones: zones, body: body));
  }

  /// The profile's zones; null when they cannot be read, so the workout keeps
  /// the ones it opened on.
  Future<HrZoneProfile?> _readZones() async {
    try {
      return await _hrZones.resolve();
    } catch (error) {
      AppLogger.instance.log(
        'Workout zones read failed',
        tag: 'workouts',
        error: error,
      );
      return null;
    }
  }

  WorkoutRecording _empty(String sportId, {required bool outdoor}) {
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
      zones: _hrZones.onPhone,
      outdoor: outdoor,
      gpsAccuracyM: null,
      findingGps: outdoor && (sportById(sportId)?.gps ?? false),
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
      return await _positionSource.hasPermission();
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
    _turnedOnSub ??= _positionSource.turnedOn().listen(
      (_) {
        if (positionFailed.value) unawaited(startGpsTracking());
      },
      onError: (Object error, StackTrace stack) => AppLogger.instance.log(
        'Workout location status failed',
        tag: 'workouts',
        error: error,
      ),
    );
    try {
      _positionSub = _positionSource.positions().listen(
        (position) {
          positionFailed.value = false;
          unawaited(_onPosition(position, generation, clientId));
        },
        onError: (Object error, StackTrace stack) {
          if (generation == _sensorGeneration) positionFailed.value = true;
          AppLogger.instance.log(
            'Workout location stream failed: ${error.runtimeType}',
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
    if (!allowed || !_isRecording(clientId) || _stepSub != null) return;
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
    final turnedOn = _turnedOnSub;
    _turnedOnSub = null;
    positionFailed.value = false;
    final steps = _stepSub;
    _stepSub = null;
    await position?.cancel();
    await turnedOn?.cancel();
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

  /// Listens to GPS, when the workout uses it, and to steps.
  Future<void> _startSensors(String clientId) async {
    if (!_isRecording(clientId)) return;
    if (_usesGps(recording.value!)) await _startGps(clientId);
    if (_isRecording(clientId)) await _listenSteps();
  }

  /// Starts finding a fix when the app may use location. The check takes a
  /// moment, so the workout is read again after it.
  Future<void> _startGps(String clientId) async {
    final allowed = await _ensureGpsPermission();
    if (!_isRecording(clientId)) return;
    final value = recording.value!;
    if (!allowed) {
      _setFinding(value, false);
      return;
    }
    if (value.session.gps.isEmpty && value.gpsAccuracyM == null) {
      _setFinding(value, true);
    }
    if (positionFailed.value) {
      final failed = _positionSub;
      _positionSub = null;
      positionFailed.value = false;
      await failed?.cancel();
      if (!_isRecording(clientId)) return;
    }
    _listenPositions();
  }

  void _setFinding(WorkoutRecording value, bool finding) {
    _track.setFinding(finding);
    final next = value.copyWith(findingGps: finding);
    recording.value = next;
    _persistMeta(next);
  }

  /// Starts GPS tracking after the user grants location permission.
  Future<void> startGpsTracking() async {
    final value = recording.value;
    if (value == null || !_usesGps(value)) return;
    if (!_isRecording(value.clientId)) return;
    await _startGps(value.clientId);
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
    // A fix cached during a pause would anchor the route where it paused.
    final resumedAt = session.pauses.isEmpty
        ? null
        : session.pauses.last.endedAt;
    if (resumedAt != null && position.at.isBefore(resumedAt)) return;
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
    if (update.valid) _stepsAtFix = session.steps ?? 0;
    final next = value.copyWith(
      session: nextSession,
      estimateDistanceM: update.valid ? update.distanceM : null,
      gpsAccuracyM: update.accuracyM,
      findingGps: update.findingGps,
      stillSince: update.stillSince,
      avgPaceSecPerKm: avgPace ?? value.avgPaceSecPerKm,
    );
    if (update.moved) stillDismissed.value = false;
    recording.value = next;
    _revision++;
    if (update.point != null) _persistRoute(next, from: points.length - 1);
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
    final usesGps = _usesGps(value);
    final distance = usesGps
        ? (session.distanceM ?? 0) +
              WorkoutTrackMath.stepsDistanceM(steps - _stepsAtFix)
        : WorkoutTrackMath.stepsDistanceM(steps);
    final pace =
        WorkoutTrackMath.paceSecPerKm(
          distanceM: distance,
          elapsedSec: elapsed,
        ) ??
        0;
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
    unawaited(push());
    await _pauseSensors();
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
    _track
      ..markMoved(now)
      ..reanchor();
    final emitted = _emit(
      // Only a route shows movement, so only a route can look still.
      value.copyWith(session: next, stillSince: _usesGps(value) ? now : null),
    );
    unawaited(push());
    await _startSensors(value.clientId);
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

  /// Ends the workout at [at], or now, closing any open pause.
  ///
  /// Returns once the finished workout is kept on the phone. The upload runs
  /// in the background; [landed] or [notSaved] reports how it went.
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
      // GPS never answered or was lost before the end: keep the distance the
      // live page showed.
      distanceM:
          value.estimateDistanceM > 0 &&
              (session.distanceM == null ||
                  _usesGps(value) && (positionFailed.value || weakFix))
          ? value.estimateDistanceM
          : session.distanceM,
    );
    final emitted = _emit(value.copyWith(session: next));
    _cancelReconnect();
    unawaited(_stopSensors());
    _activeClientId = null;
    unawaited(_liveHr?.stopMonitoring());
    unawaited(push());
    await _storage?.setActive(null);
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

  /// Sends the current session again after a failed upload. Calls while one
  /// is running do nothing; [retryError] says why it failed.
  Future<void> retryUpload() async {
    if (retrying.value) return;
    retrying.value = true;
    retryError.value = null;
    try {
      await push();
      if (notSaved.value) retryError.value = _uploadError;
    } finally {
      retrying.value = false;
    }
  }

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
          // A copy stored by an older version keeps the route in its meta.
          _persistRoute(restored, from: 0);
          _track = _trackFor(restored.session.sportId)
            ..restore(
              route: restored.session.gps,
              findingGps: restored.findingGps,
              accuracyM: restored.gpsAccuracyM,
              stillSince: restored.stillSince,
              distanceM: restored.session.distanceM,
            );
          // Resumed, then killed before a fix: the route still ends where
          // the pause began.
          final pauses = restored.session.pauses;
          final resumedAt = pauses.isEmpty ? null : pauses.last.endedAt;
          final route = restored.session.gps;
          if (resumedAt != null &&
              route.isNotEmpty &&
              route.last.at.isBefore(resumedAt)) {
            _track.reanchor();
          }
          _revision = storage.readMeta(active)?['needsUpload'] == true ? 1 : 0;
          _uploadedRevision = 0;
          _stepCounter = WorkoutStepCounter()
            ..restore(restored.session.steps ?? 0);
          // The estimate holds the steps after the last fix.
          _stepsAtFix =
              (restored.session.steps ?? 0) -
              ((restored.estimateDistanceM -
                          (restored.session.distanceM ?? 0)) /
                      WorkoutTrackMath.stepLengthM)
                  .round()
                  .clamp(0, restored.session.steps ?? 0);
          final samples = restored.session.hrSamples;
          _latestHr = samples.isEmpty ? null : samples.last.hr;
          _ensureMonitoring();
          await _startSensors(restored.clientId);
        }
      }
    }
    await retryPending();
  }

  /// Sends the workouts the server does not have the newest copy of: older
  /// ones kept on the phone first, then the current one. Runs at startup, on
  /// sign-in, when a connection returns and when the server answers again;
  /// calls that overlap send each copy once.
  Future<void> retryPending() => _retryLock.synchronized(() async {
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
    final value = recording.value;
    if (value == null) return;
    await _upload(
      value.clientId,
      value.session,
      _revision,
      current: true,
      unsentOnly: true,
    );
  });

  Future<void> _upload(
    String clientId,
    WorkoutSession session,
    int revision, {
    required bool current,
    bool unsentOnly = false,
  }) => _uploadLock.synchronized(() async {
    // An upload queued ahead of this one may have sent this copy already.
    if (unsentOnly &&
        this.clientId == clientId &&
        revision <= _uploadedRevision) {
      return;
    }
    try {
      final stored = await _uploader.upsert(clientId, session);
      _activities?.markChanged(dayKeyFor(istWallClock(session.startedAt)));
      if (current && this.clientId == clientId) {
        notSaved.value = false;
        _uploadedRevision = math.max(_uploadedRevision, revision);
        _keepServerId(clientId, stored.id);
      }
      await _afterUpload(clientId, session, current: current);
      final serverId = stored.id;
      if (session.state == WorkoutSessionState.finished &&
          serverId != null &&
          serverId.isNotEmpty) {
        landed.value = (clientId: clientId, serverId: serverId);
      }
    } catch (error) {
      _uploadError = error;
      // Another workout may have started while this one uploaded.
      if (current && this.clientId == clientId) notSaved.value = true;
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
      _cancelReconnect();
      unawaited(recordHrSample(at, bpm));
      return;
    }
    if (state.phase != LiveHrPhase.idle) {
      _reconnect?.cancel();
      _reconnect = null;
      return;
    }
    // Something else stopped the strap run, for example the Ready page
    // closing: a running workout needs it again at once. A failed start or a
    // lost link carries a message: the strap needs a moment first.
    if (state.errorMessage == null) {
      _ensureMonitoring();
    } else {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    if (!isRunning || _reconnect != null) return;
    final wait = reconnectWaits[math.min(
      _reconnectTries,
      reconnectWaits.length - 1,
    )];
    _reconnectTries++;
    _reconnect = Timer(wait, () {
      _reconnect = null;
      _ensureMonitoring();
    });
  }

  void _cancelReconnect() {
    _reconnect?.cancel();
    _reconnect = null;
    _reconnectTries = 0;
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

  /// Stores the route chunks from the one holding point [from] on.
  void _persistRoute(WorkoutRecording value, {required int from}) {
    final route = value.session.gps;
    const size = WorkoutSessionStorage.chunkSize;
    for (var chunk = from ~/ size; chunk * size < route.length; chunk++) {
      unawaited(
        _storage?.savePoints(value.clientId, chunk, [
          for (final point in route.skip(chunk * size).take(size))
            point.toJson(),
        ]),
      );
    }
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
      final route = [
        for (final json in storage.readPoints(id))
          WorkoutTrackPoint.fromJson(json),
      ];
      return _withStats(WorkoutRecording.fromJson(meta, readings, route));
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
