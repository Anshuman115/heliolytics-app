import 'dart:async';

import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/core/utils/hr_zones.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_session_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_setup_storage.dart';

/// The Live · distance frames Pen draws, highest priority first:
///
/// 1. [holdToStop] while the stop gesture is held.
/// 2. [paused] while the user has paused the workout.
/// 3. [autoPaused] when the phone has seen no movement for the fixture's
///    window and the heart rate sits in zone 1.
/// 4. [locationOff] when the sport records a route and location is denied.
/// 5. [findingGps] while the phone has no GPS fix yet.
/// 6. [gpsWeak] when the latest fix is worse than [weakAccuracyM].
/// 7. [offline] while the phone shows saved copies.
/// 8. [notSaved] when the last upload failed.
/// 9. [lapMarked] after a lap was just marked.
/// 10. [mapView] while the map is expanded.
/// 11. [recording] otherwise.
enum LiveDistanceState {
  holdToStop,
  paused,
  autoPaused,
  locationOff,
  findingGps,
  gpsWeak,
  offline,
  notSaved,
  lapMarked,
  mapView,
  recording,
}

/// Workouts › Live · distance: the run in progress.
///
/// Live heart rate comes from the strap, the goal from the Ready setup and the
/// phone values from [WorkoutRecorderService]. Every workout state change is
/// uploaded with [WorkoutSessionService.upsert]; a failed upload shows
/// [notSaved] until [retry] succeeds.
class LiveDistanceController extends GetxController {
  LiveDistanceController({
    required this.sport,
    required WorkoutRecorderService recorder,
    required LiveHrService liveHr,
    required WorkoutSessionService uploader,
    required BandSessionService band,
    required WorkoutSetupStorage setupStorage,
    required ConnectivityState connectivity,
    required NotesService notes,
    required ProfileService profile,
    DateTime Function()? now,
    Future<bool> Function()? locationAllowed,
    Future<bool> Function()? requestLocationPermission,
  }) : _recorder = recorder,
       _liveHr = liveHr,
       _uploader = uploader,
       _band = band,
       _setupStorage = setupStorage,
       _connectivity = connectivity,
       _notes = notes,
       _profile = profile,
       _now = now ?? DateTime.now,
       _locationAllowed = locationAllowed ?? _defaultLocationAllowed,
       _requestLocationPermission =
           requestLocationPermission ?? _defaultRequestLocationPermission {
    setup = Rx<WorkoutSetup>(WorkoutSetup.defaultsFor(sport));
    live = Rx<LiveHrState>(_liveHr.state.value);
    dayKey = todayDayKey(now: _now());
  }

  /// A fix worse than this many metres is drawn as weak GPS.
  static const int weakAccuracyM = 25;

  /// How long the stop button must be held before the workout ends.
  static const Duration holdDuration = Duration(seconds: 1);

  /// The sport this workout records.
  final Sport sport;

  final WorkoutRecorderService _recorder;
  final LiveHrService _liveHr;
  final WorkoutSessionService _uploader;
  final BandSessionService _band;
  final WorkoutSetupStorage _setupStorage;
  final ConnectivityState _connectivity;
  final NotesService _notes;
  final ProfileService _profile;
  final DateTime Function() _now;
  final Future<bool> Function() _locationAllowed;
  final Future<bool> Function() _requestLocationPermission;

  late final Rx<WorkoutSetup> setup;
  late final Rx<LiveHrState> live;
  late final String dayKey;

  final status = LoadStatus.loading.obs;
  final dayNotes = Rxn<DayNotes>();
  final batteryPercent = RxnInt();
  final locationGranted = true.obs;
  final notSaved = false.obs;
  final lapMarked = false.obs;
  final mapOpen = false.obs;
  final holdActive = false.obs;
  final holdProgress = 0.0.obs;
  final autoPauseDismissed = false.obs;

  Worker? _liveWorker;
  String _clientId = '';
  DateTime? _holdStartedAt;
  int? _maxHr;
  int? _bpmBeforePause;

  @override
  void onInit() {
    super.onInit();
    _liveWorker = ever(_liveHr.state, (value) => live.value = value);
    unawaited(startLive());
    unawaited(load());
  }

  @override
  void onClose() {
    _liveWorker?.dispose();
    unawaited(_liveHr.stopMonitoring());
    super.onClose();
  }

  /// Starts or restarts the live heart-rate run.
  Future<void> startLive() async {
    try {
      await _liveHr.startMonitoring();
    } catch (error) {
      AppLogger.instance.log(
        'Live workout heart rate failed',
        tag: 'workouts',
        error: error,
      );
    }
  }

  /// Starts the recording and reads the strap battery, the location
  /// permission, the profile's max heart rate and the day's notes.
  Future<void> load() async {
    status.value = LoadStatus.loading;
    setup.value = await _readSetup();
    try {
      final started = await _recorder.start(sport.id);
      _clientId = 'w_${started.session.startedAt.millisecondsSinceEpoch}';
    } catch (error) {
      AppLogger.instance.log(
        'Live workout recording failed',
        tag: 'workouts',
        error: error,
      );
      status.value = LoadStatus.failed;
      return;
    }
    await Future.wait<void>([
      _loadBattery(),
      _loadLocationPermission(),
      _loadMaxHr(),
      _loadNotes(),
      _push(),
    ]);
    status.value = LoadStatus.ready;
  }

  /// The page state Pen names, in the documented priority order.
  LiveDistanceState get state {
    if (holdActive.value) return LiveDistanceState.holdToStop;
    final value = _recorder.current;
    if (value == null) return LiveDistanceState.recording;
    if (value.session.state == WorkoutSessionState.paused) {
      return LiveDistanceState.paused;
    }
    if (_autoPaused(value)) return LiveDistanceState.autoPaused;
    if (locationOff) return LiveDistanceState.locationOff;
    if (value.findingGps) return LiveDistanceState.findingGps;
    if (gpsWeak) return LiveDistanceState.gpsWeak;
    if (_connectivity.offline.value) return LiveDistanceState.offline;
    if (notSaved.value) return LiveDistanceState.notSaved;
    if (lapMarked.value) return LiveDistanceState.lapMarked;
    if (mapOpen.value) return LiveDistanceState.mapView;
    return LiveDistanceState.recording;
  }

  /// The hand-note slot of the current frame, when the server computes it.
  ///
  /// Only the pace and still-heart-rate lines depend on the user's data. The
  /// other Pen notes are fixed for their frame and live in the view copy.
  String? get noteSlot => switch (state) {
    LiveDistanceState.recording => 'workouts.live-distance.00-recording',
    LiveDistanceState.holdToStop => 'workouts.live-distance.03-hold-to-stop',
    LiveDistanceState.autoPaused =>
      'workouts.live-distance.05-looks-like-you-stopped',
    LiveDistanceState.paused ||
    LiveDistanceState.locationOff ||
    LiveDistanceState.findingGps ||
    LiveDistanceState.gpsWeak ||
    LiveDistanceState.offline ||
    LiveDistanceState.notSaved ||
    LiveDistanceState.lapMarked ||
    LiveDistanceState.mapView => null,
  };

  /// The server's hand note for the current frame, or null when it has none.
  String? get note {
    final slot = noteSlot;
    return slot == null ? null : dayNotes.value?.text(slot);
  }

  WorkoutSession? get session => _recorder.session;

  /// The route the phone has recorded, oldest point first.
  List<WorkoutTrackPoint> get track =>
      session?.gps ?? const <WorkoutTrackPoint>[];

  WorkoutSessionState? get sessionState => session?.state;

  DateTime? get startedAt => session?.startedAt;

  /// The id the workout is stored under; empty until the recording starts.
  String get clientId => _clientId;

  int get elapsedSec => session?.elapsedSec ?? 0;

  int? get steps => session?.steps;

  /// The newest strap heart rate, kept after it ages.
  int? get bpm => live.value.bpm;

  /// The estimated maximum heart rate, from the profile's age when the
  /// profile is served, else [defaultMaxHrFallback].
  int get maxHr => _maxHr ?? defaultMaxHrFallback;

  /// The six zone lower bounds from the app's rest plus five zone model.
  List<int> get zoneLowerBounds => hrZoneLowerBounds(maxHr);

  /// The zone the newest heart rate sits in; null without a reading.
  int? get zone {
    final value = bpm;
    return value == null ? null : hrZoneFor(value, zoneLowerBounds);
  }

  /// The bpm range of [zone], 1 to 5. The top zone is open ended.
  ({int low, int high})? get zoneRange {
    final index = zone;
    if (index == null) return null;
    final bounds = zoneLowerBounds;
    final low = bounds[index];
    final high = index >= 5 ? low : bounds[index + 1] - 1;
    return (low: low, high: high);
  }

  int? get gpsAccuracyM => _recorder.current?.gpsAccuracyM;

  bool get findingGps => _recorder.current?.findingGps ?? false;

  /// True when the sport records a route and location permission is denied.
  bool get locationOff =>
      sport.gps && setup.value.outdoor && !locationGranted.value;

  /// True when the latest fix is worse than [weakAccuracyM].
  bool get gpsWeak {
    final accuracy = gpsAccuracyM;
    return accuracy != null && accuracy > weakAccuracyM;
  }

  /// True when pace and distance come from steps instead of GPS.
  bool get usesSteps => locationOff || gpsWeak;

  /// The distance the frame draws: steps while GPS is weak or absent.
  int? get distanceM {
    final value = _recorder.current;
    if (value == null) return null;
    return usesSteps ? value.estimateDistanceM : value.session.distanceM;
  }

  double? get distanceKm {
    final metres = distanceM;
    return metres == null ? null : metres / 1000;
  }

  bool get distanceApproximate => usesSteps;

  /// The pace the frame draws: steps while GPS is weak or absent.
  int? get paceSecPerKm {
    final value = _recorder.current;
    if (value == null) return null;
    return usesSteps ? value.estimatePaceSecPerKm : value.session.paceSecPerKm;
  }

  int? get averagePaceSecPerKm => _recorder.current?.avgPaceSecPerKm;

  int? get averageBpm => _recorder.current?.avgBpm;

  int? get kcal => _recorder.current?.kcal;

  int? get goalDistanceM =>
      setup.value.goal == DistanceGoal.distance ? setup.value.distanceM : null;

  /// Whole kilometres done, as Pen's "KM 4 OF 8" counts them.
  int get kmDone => (distanceM ?? 0) ~/ 1000;

  /// Whole kilometres in the goal, or 0 when the sport has no distance goal.
  int get kmGoal => (goalDistanceM ?? 0) ~/ 1000;

  DateTime? get stillSince => _recorder.current?.stillSince;

  /// How long the phone has seen no movement.
  int get stillSec {
    final since = stillSince;
    return since == null ? 0 : _now().difference(since).inSeconds;
  }

  /// How long the workout has been paused.
  int get pausedSec {
    final current = session;
    if (current == null) return 0;
    for (final pause in current.pauses.reversed) {
      if (pause.endedAt == null) {
        return _now().difference(pause.startedAt).inSeconds;
      }
    }
    return 0;
  }

  /// The drop in heart rate since the pause started, when both readings exist.
  int? get pauseHrDropBpm {
    final before = _bpmBeforePause;
    final now = bpm;
    if (before == null || now == null) return null;
    return (before - now).clamp(0, 999);
  }

  /// The laps marked, oldest first.
  List<WorkoutLap> get laps => session?.laps ?? const <WorkoutLap>[];

  /// Each lap's length in seconds, computed from the times it was marked.
  List<({int n, int sec})> get lapTimes {
    final current = session;
    if (current == null) return const <({int n, int sec})>[];
    final rows = <({int n, int sec})>[];
    var previous = current.startedAt;
    for (final lap in current.laps) {
      rows.add((n: lap.n, sec: lap.at.difference(previous).inSeconds));
      previous = lap.at;
    }
    return rows;
  }

  /// The length of the newest lap, for the toast after marking one.
  int? get latestLapSec {
    final rows = lapTimes;
    return rows.isEmpty ? null : rows.last.sec;
  }

  bool get offline => _connectivity.offline.value;

  /// Pauses the workout.
  Future<void> pause() async {
    _bpmBeforePause = bpm;
    lapMarked.value = false;
    final value = await _recorder.pause();
    await _push(value?.session);
  }

  /// Resumes a paused workout.
  Future<void> resume() async {
    lapMarked.value = false;
    final value = await _recorder.resume();
    await _push(value?.session);
  }

  /// Marks a lap and shows the lap frame until the next action.
  Future<void> lap() async {
    final value = await _recorder.lap();
    if (value != null) lapMarked.value = true;
    await _push(value?.session);
  }

  /// Ends the workout.
  Future<void> stop() async {
    _holdStartedAt = null;
    holdActive.value = false;
    holdProgress.value = 1;
    final value = await _recorder.stop();
    await _push(value?.session);
  }

  /// Uploads the current session again after a failed upload.
  Future<void> retry() => _push();

  /// Dismisses the auto-pause suggestion without ending the workout.
  void keepGoing() => autoPauseDismissed.value = true;

  /// Ends the workout at the moment the phone last saw movement.
  Future<void> endAtStill() async {
    _holdStartedAt = null;
    holdActive.value = false;
    holdProgress.value = 1;
    final value = await _recorder.stop(at: stillSince);
    await _push(value?.session);
  }

  void dismissLapMark() => lapMarked.value = false;

  void toggleMap() => mapOpen.value = !mapOpen.value;

  /// Starts the stop gesture.
  Future<void> beginHold() async {
    if (holdActive.value) return;
    _holdStartedAt = _now();
    holdProgress.value = 0;
    holdActive.value = true;
  }

  /// Advances the stop gesture from the clock. Returns true when the workout
  /// ended because the hold reached [holdDuration].
  Future<bool> updateHold() async {
    if (!holdActive.value) return false;
    final started = _holdStartedAt;
    if (started == null) return false;
    final progress =
        _now().difference(started).inMilliseconds / holdDuration.inMilliseconds;
    if (progress >= 1) {
      await completeHold();
      return true;
    }
    holdProgress.value = progress.clamp(0.0, 1.0);
    return false;
  }

  /// Releases the stop gesture before it completes.
  void cancelHold() {
    _holdStartedAt = null;
    holdActive.value = false;
    holdProgress.value = 0;
  }

  Future<void> completeHold() async {
    if (!holdActive.value) return;
    _holdStartedAt = null;
    holdActive.value = false;
    await stop();
  }

  /// Requests the location permission the recording needs.
  Future<void> requestLocation() async {
    try {
      locationGranted.value = await _requestLocationPermission();
    } catch (error) {
      AppLogger.instance.log(
        'Live workout location request failed',
        tag: 'workouts',
        error: error,
      );
      locationGranted.value = false;
    }
  }

  Future<void> _push([WorkoutSession? value]) async {
    final current = value ?? session;
    if (current == null || _clientId.isEmpty) return;
    try {
      await _uploader.upsert(_clientId, current);
      notSaved.value = false;
    } catch (error) {
      notSaved.value = true;
      AppLogger.instance.log(
        'Live workout upload failed',
        tag: 'workouts',
        error: error,
      );
    }
  }

  bool _autoPaused(WorkoutRecording value) {
    if (autoPauseDismissed.value) return false;
    if (value.session.state != WorkoutSessionState.recording) return false;
    final since = value.stillSince;
    if (since == null) return false;
    if (_now().difference(since) < value.autoPauseAfter) return false;
    return zone == 1;
  }

  Future<WorkoutSetup> _readSetup() async {
    try {
      return await _setupStorage.read(sport.id) ??
          WorkoutSetup.defaultsFor(sport);
    } catch (error) {
      AppLogger.instance.log(
        'Live workout setup read failed',
        tag: 'workouts',
        error: error,
      );
      return WorkoutSetup.defaultsFor(sport);
    }
  }

  Future<void> _loadBattery() async {
    try {
      batteryPercent.value = await _band.savedBattery();
    } catch (error) {
      AppLogger.instance.log(
        'Live workout battery read failed',
        tag: 'workouts',
        error: error,
      );
    }
  }

  Future<void> _loadLocationPermission() async {
    if (!sport.gps || !setup.value.outdoor) {
      locationGranted.value = true;
      return;
    }
    try {
      locationGranted.value = await _locationAllowed();
    } catch (error) {
      AppLogger.instance.log(
        'Live workout location check failed',
        tag: 'workouts',
        error: error,
      );
      locationGranted.value = false;
    }
  }

  Future<void> _loadMaxHr() async {
    try {
      final profile = await _profile.fetchProfile();
      final birthDate = profile.birthDate;
      if (birthDate == null) return;
      _maxHr = maxHrFromBirthDate(birthDate, today: _now());
    } catch (error) {
      AppLogger.instance.log(
        'Live workout profile read failed',
        tag: 'workouts',
        error: error,
      );
    }
  }

  Future<void> _loadNotes() async {
    try {
      dayNotes.value = await _notes.fetchDay(dayKey);
    } catch (error) {
      AppLogger.instance.log(
        'Live workout notes failed',
        tag: 'workouts',
        error: error,
      );
    }
  }

  static Future<bool> _defaultLocationAllowed() async {
    final status = await Permission.locationWhenInUse.status;
    return status.isGranted || status.isLimited;
  }

  static Future<bool> _defaultRequestLocationPermission() async {
    final status = await Permission.locationWhenInUse.request();
    return status.isGranted || status.isLimited;
  }
}
