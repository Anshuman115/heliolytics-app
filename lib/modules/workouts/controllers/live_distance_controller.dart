import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/haptics/workout_haptics.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/models/workout_setup.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/data/services/workouts/workout_location_permission.dart';
import 'package:heliolytics/data/services/workouts/strap_release.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/data/services/workouts/workout_setup_storage.dart';
import 'package:heliolytics/modules/workouts/controllers/workout_zone_feedback.dart';
import 'package:heliolytics/modules/workouts/views/route_location_prompt.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The Live · distance frames OpenPencil draws, highest priority first:
///
/// 1. [paused] while the user has paused the workout.
/// 2. [autoPaused] when the phone has seen no movement for the fixture's
///    window and the heart rate has sat in zone 1 since then.
/// 3. [locationOff] when the sport records a route and location is denied.
/// 4. [findingGps] while the phone has no GPS fix yet.
/// 5. [gpsWeak] when the latest fix is worse than [weakAccuracyM].
/// 6. [offline] while the phone shows saved copies.
/// 7. [notSaved] when the last upload failed.
/// 8. [mapView] while the map is expanded.
/// 9. [recording] otherwise.
enum LiveDistanceState {
  paused,
  autoPaused,
  locationOff,
  findingGps,
  gpsWeak,
  offline,
  notSaved,
  mapView,
  recording,
}

/// Workouts › Live · distance: the run in progress.
///
/// Live heart rate comes from the strap, Outdoor from the Ready setup and the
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
    DateTime Function()? now,
    Future<bool> Function()? locationAllowed,
    Future<bool> Function()? requestLocationPermission,
    void Function(String clientId)? openSummary,
  }) : _recorder = recorder,
       _liveHr = liveHr,
       _band = band,
       _setupStorage = setupStorage,
       _connectivity = connectivity,
       _now = now ?? DateTime.now,
       _locationAllowed = locationAllowed ?? _defaultLocationAllowed,
       _requestLocationPermission =
           requestLocationPermission ?? turnOnRouteLocation,
       _openSummary = openSummary ?? _defaultOpenSummary {
    setup = Rx<WorkoutSetup>(WorkoutSetup.defaultsFor(sport));
    live = Rx<LiveHrState>(_liveHr.state.value);
    dayKey = todayDayKey(now: _now());
  }

  /// A fix worse than this many metres is drawn as weak GPS.
  static const int weakAccuracyM = WorkoutRecorderService.weakAccuracyM;

  /// The sport this workout records.
  final Sport sport;

  final WorkoutRecorderService _recorder;
  final LiveHrService _liveHr;
  final BandSessionService _band;
  final WorkoutSetupStorage _setupStorage;
  final ConnectivityState _connectivity;
  final DateTime Function() _now;
  final Future<bool> Function() _locationAllowed;
  final Future<bool> Function() _requestLocationPermission;

  /// Opens the summary of the finished workout from the phone's copy; the
  /// summary moves to the server's copy when the upload lands.
  final void Function(String clientId) _openSummary;

  static void _defaultOpenSummary(String clientId) {
    unawaited(Get.offNamed<void>(Routes.workoutSummaryLocal(clientId)));
  }

  late final Rx<WorkoutSetup> setup;
  late final Rx<LiveHrState> live;
  late final String dayKey;

  final status = LoadStatus.loading.obs;
  final batteryPercent = RxnInt();
  final locationGranted = true.obs;
  final mapOpen = false.obs;

  /// True while the page asks whether to end the workout. The workout keeps
  /// recording meanwhile.
  final endAsked = false.obs;

  /// Bumped once a second while the page is open, so the clocks move without
  /// a sensor update.
  final tick = 0.obs;

  Worker? _liveWorker;
  Worker? _strapWorker;
  Worker? _endWorker;
  Worker? _positionWorker;
  final WorkoutZoneFeedback _zoneFeedback = WorkoutZoneFeedback();

  /// The workout last seen and whether it was paused, to notice a pause from
  /// any place: this page, the capsule or the notification.
  String? _seenId;
  bool _seenPaused = false;

  /// The live heart rate at the moment the current pause began; null when that
  /// moment was not seen.
  int? _bpmBeforePause;

  /// The still stretch the page asks about. The heart rate chose to ask; it
  /// does not take the question back.
  (String, DateTime?)? _stillAsked;

  /// The workout this page shows while it has not ended it itself.
  String? _attachedId;

  @override
  void onInit() {
    super.onInit();
    _liveWorker = ever(_liveHr.state, (value) {
      live.value = value;
      _zoneFeedback.onLive(value, _recorder.current);
    });
    _strapWorker = onStrapReleased(_band, () {
      if (!isClosed) unawaited(startLive());
    });
    _watchPause(_recorder.current);
    _endWorker = ever(_recorder.recording, _onRecording);
    // The stream knows first: right after the switch moves, the phone can
    // still answer the old way when asked.
    _positionWorker = ever(
      _recorder.positionFailed,
      (failed) => locationGranted.value = !failed,
    );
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
    _strapWorker?.dispose();
    _endWorker?.dispose();
    _positionWorker?.dispose();
    _zoneFeedback.dispose();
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
  /// permission and the profile's max heart rate.
  Future<void> load() async {
    status.value = LoadStatus.loading;
    setup.value = await _readSetup();
    try {
      final recording = await _recorder.startOrAttach(
        sport.id,
        outdoor: setup.value.outdoor,
      );
      setup.value = WorkoutSetup(outdoor: recording.outdoor);
      _attachedId = recording.clientId;
    } catch (error) {
      AppLogger.instance.log(
        'Live workout recording failed',
        tag: 'workouts',
        error: error,
      );
      status.value = LoadStatus.failed;
      return;
    }
    unawaited(_recorder.push());
    await Future.wait<void>([_loadBattery(), _loadLocationPermission()]);
    status.value = LoadStatus.ready;
  }

  /// The page state OpenPencil names, in the documented priority order.
  LiveDistanceState get state {
    tick.value;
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
    if (mapOpen.value) return LiveDistanceState.mapView;
    return LiveDistanceState.recording;
  }

  WorkoutSession? get session => _recorder.session;

  /// The workout's pauses, which break the drawn route.
  List<WorkoutPause> get pauses => session?.pauses ?? const <WorkoutPause>[];

  /// The route the phone has recorded, oldest point first.
  List<WorkoutTrackPoint> get track =>
      session?.gps ?? const <WorkoutTrackPoint>[];

  WorkoutSessionState? get sessionState => session?.state;

  DateTime? get startedAt => session?.startedAt;

  /// The id the workout is stored under; empty until the recording starts.
  String get clientId => _recorder.clientId ?? '';

  int get elapsedSec {
    tick.value;
    return session == null ? 0 : _recorder.elapsedSecAt(_now());
  }

  int? get steps => session?.steps;

  /// Why the strap sends no heart rate, or null while it does or may yet.
  String? get heartRateReason =>
      live.value.isMonitoring ? null : live.value.errorMessage;

  /// True while no heart rate comes in: the strap is away, or connected with
  /// no fresh reading.
  bool get heartRateMissing => live.value.isStale || heartRateReason != null;

  /// The strap heart rate while it is live; null once the newest sample has
  /// aged, so the zone chip clears instead of showing an old reading.
  int? get liveBpm => live.value.isLive ? live.value.bpm : null;

  /// The zone [liveBpm] sits in, 1 to 5, against the maximum and zone starts
  /// the workout started with; null without a live reading.
  int? get zone => _recorder.current?.zones.model.liveZoneOf(liveBpm);

  int? get gpsAccuracyM => _recorder.current?.gpsAccuracyM;

  bool get findingGps => _recorder.current?.findingGps ?? false;

  /// True when this workout records a route: a GPS sport with Outdoor on.
  bool get usesRoute => sport.gps && setup.value.outdoor;

  /// True when the sport records a route and location permission is denied.
  bool get locationOff => usesRoute && !locationGranted.value;

  /// True when the latest fix is worse than [weakAccuracyM].
  bool get gpsWeak => _recorder.weakFix;

  /// True when pace and distance come from steps instead of GPS.
  bool get usesSteps =>
      locationOff || gpsWeak || (sport.gps && !setup.value.outdoor);

  /// The distance the frame draws. While GPS is weak or absent it is what GPS
  /// measured plus the steps since.
  int? get distanceM => _recorder.distanceFor(steps: usesSteps);

  bool get distanceApproximate => usesSteps;

  /// The pace the frame draws: steps while GPS is weak or absent.
  int? get paceSecPerKm => _recorder.paceFor(steps: usesSteps);

  /// True while the hero would show a pace and there is none, so it shows the
  /// time instead.
  bool get noPace => switch (state) {
    LiveDistanceState.paused ||
    LiveDistanceState.autoPaused ||
    LiveDistanceState.findingGps => false,
    _ => paceSecPerKm == null,
  };

  int? get averagePaceSecPerKm => _recorder.current?.avgPaceSecPerKm;

  int? get averageBpm => _recorder.current?.avgBpm;

  int? get kcal => _recorder.current?.kcal;

  DateTime? get stillSince => _recorder.current?.stillSince;

  /// How long the phone has seen no movement.
  int get stillSec {
    tick.value;
    final since = stillSince;
    return since == null ? 0 : _now().difference(since).inSeconds;
  }

  /// How long the workout has been paused.
  int get pausedSec {
    tick.value;
    final current = session;
    if (current == null) return 0;
    for (final pause in current.pauses.reversed) {
      if (pause.endedAt == null) {
        return _now().difference(pause.startedAt).inSeconds;
      }
    }
    return 0;
  }

  /// The fall in heart rate since the pause started, negative for a rise; null
  /// unless both readings were live.
  int? get pauseHrDropBpm {
    final before = _bpmBeforePause;
    final now = liveBpm;
    if (before == null || now == null) return null;
    return before - now;
  }

  bool get offline => _connectivity.offline.value;

  /// True while the server holds an older copy than the phone.
  RxBool get notSaved => _recorder.notSaved;

  /// Pauses the workout.
  Future<void> pause() => _recorder.pauseWithFeedback();

  /// Resumes a paused workout.
  Future<void> resume() => _recorder.resumeWithFeedback();

  /// Asks whether to end the workout.
  void askEnd() => endAsked.value = true;

  /// Closes the question; the workout never stopped recording.
  void cancelEnd() => endAsked.value = false;

  /// Ends the workout and opens its summary.
  Future<void> stop() => _end(_recorder.stopWithFeedback);

  /// Uploads the current session again after a failed upload.
  Future<void> retry() => _recorder.retryUpload();

  /// Dismisses the still question without ending the workout.
  void keepGoing() => _recorder.dismissStill();

  /// Ends the workout at the moment the phone last saw movement.
  Future<void> endAtStill() => _end(_recorder.stopAtStillWithFeedback);

  Future<void> _end(Future<void> Function() end) async {
    endAsked.value = false;
    final clientId = _recorder.clientId;
    if (clientId == null || !_recorder.isRunning) return;
    _attachedId = null;
    await end();
    _openSummary(clientId);
  }

  /// Opens the summary when the workout ends elsewhere, as from the
  /// notification's End.
  void _onRecording(WorkoutRecording? value) {
    _zoneFeedback.onRecording(value);
    _watchPause(value);
    if (value == null || value.clientId != _attachedId) return;
    if (value.session.state != WorkoutSessionState.finished) return;
    _attachedId = null;
    _openSummary(value.clientId);
  }

  /// Keeps the live heart rate at the moment a pause begins. A workout first
  /// seen paused has none: its pause began before the page looked.
  void _watchPause(WorkoutRecording? value) {
    final paused = value?.session.state == WorkoutSessionState.paused;
    if (value?.clientId != _seenId) {
      _seenId = value?.clientId;
      _bpmBeforePause = null;
    } else if (paused != _seenPaused) {
      _bpmBeforePause = paused ? liveBpm : null;
    }
    _seenPaused = paused;
  }

  void toggleMap() => mapOpen.value = !mapOpen.value;

  /// True while a retry of a failed upload is running.
  bool get retrying => _recorder.retrying.value;

  /// Why the newest retry failed, or null.
  Object? get retryError => _recorder.retryError.value;

  /// Reads location again after the user may have changed it in settings, and
  /// starts GPS when it is on again.
  Future<void> recheckLocation() async {
    await _loadLocationPermission();
    if (!isClosed && locationGranted.value) {
      await _recorder.startGpsTracking();
    }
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
    if (!_recorder.asksStillAt(_now())) {
      _stillAsked = null;
      return false;
    }
    final still = (clientId, stillSince);
    if (_stillAsked == still) return true;
    if (zone != 1) return false;
    _stillAsked = still;
    return true;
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

  static const PlatformWorkoutLocationPermission _locationPermission =
      PlatformWorkoutLocationPermission();

  static Future<bool> _defaultLocationAllowed() =>
      _locationPermission.isUsable();
}
