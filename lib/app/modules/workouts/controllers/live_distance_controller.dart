import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/core/utils/distance_progress.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_location_permission.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_setup_storage.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The Live · distance frames OpenPencil draws, highest priority first:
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
/// phone values from [WorkoutRecorderService]. The recorder owns the workout
/// and its upload path: reopening this page attaches to the running workout
/// instead of starting a new one, and a failed upload shows [notSaved] until
/// [retry] succeeds.
class LiveDistanceController extends GetxController {
  LiveDistanceController({
    required this.sport,
    required WorkoutRecorderService recorder,
    required LiveHrService liveHr,
    required BandSessionService band,
    required WorkoutSetupStorage setupStorage,
    required ConnectivityState connectivity,
    required NotesService notes,
    DateTime Function()? now,
    Future<bool> Function()? locationAllowed,
    Future<bool> Function()? requestLocationPermission,
    void Function(String id, {bool local})? openSummary,
  }) : _recorder = recorder,
       _liveHr = liveHr,
       _band = band,
       _setupStorage = setupStorage,
       _connectivity = connectivity,
       _notes = notes,
       _now = now ?? DateTime.now,
       _locationAllowed = locationAllowed ?? _defaultLocationAllowed,
       _requestLocationPermission =
           requestLocationPermission ?? _defaultRequestLocationPermission,
       _openSummary = openSummary ?? _defaultOpenSummary {
    setup = Rx<WorkoutSetup>(WorkoutSetup.defaultsFor(sport));
    live = Rx<LiveHrState>(_liveHr.state.value);
    dayKey = todayDayKey(now: _now());
  }

  /// A fix worse than this many metres is drawn as weak GPS.
  static const int weakAccuracyM = WorkoutRecorderService.weakAccuracyM;

  /// How long the stop button must be held before the workout ends.
  static const Duration holdDuration = Duration(seconds: 1);

  /// The sport this workout records.
  final Sport sport;

  final WorkoutRecorderService _recorder;
  final LiveHrService _liveHr;
  final BandSessionService _band;
  final WorkoutSetupStorage _setupStorage;
  final ConnectivityState _connectivity;
  final NotesService _notes;
  final DateTime Function() _now;
  final Future<bool> Function() _locationAllowed;
  final Future<bool> Function() _requestLocationPermission;

  /// Opens the summary of a finished workout: by server id when saved, or the
  /// phone's copy under its client id when the upload is not saved yet.
  final void Function(String id, {bool local}) _openSummary;

  static void _defaultOpenSummary(String id, {bool local = false}) {
    unawaited(
      Get.offNamed<void>(
        local ? Routes.workoutSummaryLocal(id) : Routes.workoutSummary(id),
      ),
    );
  }

  late final Rx<WorkoutSetup> setup;
  late final Rx<LiveHrState> live;
  late final String dayKey;

  final status = LoadStatus.loading.obs;
  final dayNotes = Rxn<DayNotes>();
  final batteryPercent = RxnInt();
  final locationGranted = true.obs;
  final lapMarked = false.obs;
  final mapOpen = false.obs;
  final holdActive = false.obs;
  final holdProgress = 0.0.obs;

  Worker? _liveWorker;
  DateTime? _holdStartedAt;
  int? _bpmBeforePause;

  @override
  void onInit() {
    super.onInit();
    _liveWorker = ever(_liveHr.state, (value) => live.value = value);
    // Built lazily inside a build: wait for it to finish before the strap
    // state writes that notify other widgets.
    unawaited(
      Future<void>.microtask(() {
        if (!isClosed) return startLive();
      }),
    );
    unawaited(load());
  }

  @override
  void onClose() {
    _liveWorker?.dispose();
    // A running workout keeps its strap heart rate after the page closes.
    if (!_recorder.isRunning) unawaited(_liveHr.stopMonitoring());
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
      await _recorder.startOrAttach(sport.id, outdoor: setup.value.outdoor);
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
      _loadNotes(),
      _recorder.push(),
    ]);
    status.value = LoadStatus.ready;
  }

  /// The page state OpenPencil names, in the documented priority order.
  LiveDistanceState get state {
    if (holdActive.value) return LiveDistanceState.holdToStop;
    final value = _recorder.current;
    if (value == null) return LiveDistanceState.recording;
    if (value.session.state == WorkoutSessionState.paused) {
      return LiveDistanceState.paused;
    }
    if (_autoPaused()) return LiveDistanceState.autoPaused;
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
  /// other OpenPencil notes are fixed for their frame and live in the view copy.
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
  String get clientId => _recorder.clientId ?? '';

  int get elapsedSec => session == null ? 0 : _recorder.elapsedSecAt(_now());

  int? get steps => session?.steps;

  /// The newest strap heart rate, kept after it ages.
  int? get bpm => live.value.bpm;

  /// The strap heart rate while it is live; null once the newest sample has
  /// aged, so the zone chip clears instead of showing an old reading.
  int? get liveBpm => live.value.isLive ? live.value.bpm : null;

  /// The zone [liveBpm] sits in, 1 to 5, against the maximum and zone starts
  /// the workout started with; null without a live reading.
  int? get zone => _recorder.current?.zones.model.liveZoneOf(liveBpm);

  int? get gpsAccuracyM => _recorder.current?.gpsAccuracyM;

  bool get findingGps => _recorder.current?.findingGps ?? false;

  /// True when the sport records a route and location permission is denied.
  bool get locationOff =>
      sport.gps && setup.value.outdoor && !locationGranted.value;

  /// True when the latest fix is worse than [weakAccuracyM].
  bool get gpsWeak => _recorder.weakFix;

  /// True when pace and distance come from steps instead of GPS.
  bool get usesSteps =>
      locationOff || gpsWeak || (sport.gps && !setup.value.outdoor);

  /// The distance the frame draws: steps while GPS is weak or absent.
  int? get distanceM => _recorder.distanceFor(steps: usesSteps);

  double? get distanceKm {
    final metres = distanceM;
    return metres == null ? null : metres / 1000;
  }

  bool get distanceApproximate => usesSteps;

  /// The pace the frame draws: steps while GPS is weak or absent.
  int? get paceSecPerKm => _recorder.paceFor(steps: usesSteps);

  int? get averagePaceSecPerKm => _recorder.current?.avgPaceSecPerKm;

  int? get averageBpm => _recorder.current?.avgBpm;

  int? get kcal => _recorder.current?.kcal;

  int? get goalDistanceM => setup.value.distanceGoalM;

  DistanceProgress get _distanceProgress =>
      DistanceProgress(distanceM: distanceM, goalM: goalDistanceM);

  /// Whole kilometres done, as OpenPencil's "KM 4 OF 8" counts them.
  int get kmDone => _distanceProgress.kmDone;

  /// Whole kilometres in the goal, or 0 when the sport has no distance goal.
  int get kmGoal => _distanceProgress.kmGoal ?? 0;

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

  /// True while the server holds an older copy than the phone.
  RxBool get notSaved => _recorder.notSaved;

  /// Pauses the workout.
  Future<void> pause() async {
    _bpmBeforePause = bpm;
    lapMarked.value = false;
    await _recorder.pause();
  }

  /// Resumes a paused workout.
  Future<void> resume() async {
    lapMarked.value = false;
    await _recorder.resume();
  }

  /// Marks a lap and shows the lap frame until the next action.
  Future<void> lap() async {
    final value = await _recorder.lap();
    if (value != null) lapMarked.value = true;
  }

  /// Ends the workout, then opens its summary: the served detail when the
  /// upload is saved, else the phone's copy.
  Future<void> stop() async {
    _holdStartedAt = null;
    holdActive.value = false;
    holdProgress.value = 1;
    await _recorder.stop();
    _openFinishedSummary();
  }

  /// Uploads the current session again after a failed upload.
  Future<void> retry() => _recorder.retryUpload();

  /// Dismisses the still question without ending the workout.
  void keepGoing() => _recorder.dismissStill();

  /// Ends the workout at the moment the phone last saw movement.
  Future<void> endAtStill() async {
    _holdStartedAt = null;
    holdActive.value = false;
    holdProgress.value = 1;
    await _recorder.stopAtStill();
    _openFinishedSummary();
  }

  /// Opens the finished workout's summary. An unsaved upload opens the phone's
  /// copy; a saved upload opens the server detail by the id it returned.
  void _openFinishedSummary() {
    final value = _recorder.current;
    if (value == null) return;
    if (value.session.state != WorkoutSessionState.finished) return;
    if (_recorder.notSaved.value) {
      _openSummary(value.clientId, local: true);
      return;
    }
    final id = value.session.id;
    if (id == null || id.isEmpty) return;
    _openSummary(id);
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

  /// Requests the location permission the recording needs and starts the GPS
  /// source once it is granted.
  Future<void> requestLocation() async {
    if (!sport.gps || !setup.value.outdoor) {
      locationGranted.value = true;
      return;
    }
    try {
      final granted = await _requestLocationPermission();
      locationGranted.value = granted;
      if (granted) await _recorder.startGpsTracking();
    } catch (error) {
      AppLogger.instance.log(
        'Live workout location request failed',
        tag: 'workouts',
        error: error,
      );
      locationGranted.value = false;
    }
  }

  bool _autoPaused() {
    if (!_recorder.asksStillAt(_now())) return false;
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

  static const WorkoutLocationPermission _locationPermission =
      PlatformWorkoutLocationPermission();

  static Future<bool> _defaultLocationAllowed() =>
      _locationPermission.isAllowed();

  static Future<bool> _defaultRequestLocationPermission() =>
      _locationPermission.request();
}
