import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/haptics/workout_haptics.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/data/services/workouts/strap_release.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/modules/workouts/controllers/workout_zone_feedback.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The Live · modes frames OpenPencil draws: [strapAway] while the strap is
/// not connected, else [free].
enum LiveModesState { strapAway, free }

/// Workouts › Live · modes: a workout in progress of any sport but distance.
///
/// It counts up until the user ends it. Live heart rate comes from the strap
/// and the phone values from [WorkoutRecorderService], the same recorder the
/// Live · distance screen runs. The recorder owns the workout and its upload:
/// reopening this page attaches to the running workout instead of starting a
/// new one.
class LiveModesController extends GetxController {
  LiveModesController({
    required this.sport,
    required WorkoutRecorderService recorder,
    required LiveHrService liveHr,
    required BandSessionService band,
    required ConnectivityState connectivity,
    DateTime Function()? now,
    void Function(String clientId)? openSummary,
  }) : _recorder = recorder,
       _liveHr = liveHr,
       _band = band,
       _connectivity = connectivity,
       _now = now ?? DateTime.now,
       _openSummary = openSummary ?? _defaultOpenSummary {
    live = Rx<LiveHrState>(_liveHr.state.value);
    dayKey = todayDayKey(now: _now());
  }

  /// How often the clock recomputes.
  static const Duration tickInterval = Duration(seconds: 1);

  /// The lowest zone OpenPencil counts as Hard.
  static const int hardZoneLow = 4;

  /// The sport this workout records.
  final Sport sport;

  final WorkoutRecorderService _recorder;
  final LiveHrService _liveHr;
  final BandSessionService _band;
  final ConnectivityState _connectivity;
  final DateTime Function() _now;

  /// Opens the summary of the finished workout from the phone's copy; the
  /// summary moves to the server's copy when the upload lands.
  final void Function(String clientId) _openSummary;

  static void _defaultOpenSummary(String clientId) {
    unawaited(Get.offNamed<void>(Routes.workoutSummaryLocal(clientId)));
  }

  late final Rx<LiveHrState> live;
  late final String dayKey;

  final status = LoadStatus.loading.obs;
  final batteryPercent = RxnInt();

  /// True while the page asks whether to end the workout. The workout keeps
  /// recording meanwhile.
  final endAsked = false.obs;

  /// True while a Retry the user tapped is connecting.
  final connecting = false.obs;

  /// Bumped every [tickInterval] so the clock redraws.
  final tick = 0.obs;

  Worker? _liveWorker;
  Worker? _strapWorker;
  Worker? _endWorker;
  final WorkoutZoneFeedback _zoneFeedback = WorkoutZoneFeedback();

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
    _endWorker = ever(_recorder.recording, _onRecording);
    unawaited(load());
  }

  @override
  void onClose() {
    _liveWorker?.dispose();
    _strapWorker?.dispose();
    _endWorker?.dispose();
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

  /// The strap strip's Retry: a fresh live heart-rate run, busy until it has
  /// started or failed. A stale run is stopped first, or nothing would start.
  Future<void> retryLive() async {
    if (connecting.value) return;
    connecting.value = true;
    try {
      if (_liveHr.state.value.isStale) await _liveHr.stopMonitoring();
      await startLive();
    } finally {
      connecting.value = false;
    }
  }

  /// Attaches to the running workout, or starts one, then reads the strap
  /// battery.
  Future<void> load() async {
    status.value = LoadStatus.loading;
    // Built lazily inside a build: wait for it to finish before the recorder
    // writes that notify other widgets.
    await Future<void>.value();
    try {
      _attachedId = (await _recorder.startOrAttach(sport.id)).clientId;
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
    await Future.wait<void>([startLive(), _loadBattery()]);
    status.value = LoadStatus.ready;
  }

  LiveModesState get state =>
      strapAway ? LiveModesState.strapAway : LiveModesState.free;

  WorkoutRecording? get recording => _recorder.current;

  WorkoutSession? get session => _recorder.session;

  WorkoutSessionState? get sessionState => session?.state;

  /// True when the strap is not streaming, so the screen shows the strap
  /// away frame and pauses every heart-rate value.
  bool get strapAway =>
      connecting.value ||
      live.value.phase == LiveHrPhase.idle ||
      live.value.phase == LiveHrPhase.stale;

  /// True when the strap is connected but its readings stopped.
  bool get readingsStopped => live.value.isStale && !connecting.value;

  bool get offline => _connectivity.offline.value;

  /// True while the server holds an older copy than the phone.
  bool get notSaved => _recorder.notSaved.value;

  /// True while a retry of a failed upload is running.
  bool get retrying => _recorder.retrying.value;

  /// Why the newest retry failed, or null.
  Object? get retryError => _recorder.retryError.value;

  /// Uploads the current session again after a failed upload.
  Future<void> retryUpload() => _recorder.retryUpload();

  /// Seconds the workout has run, pauses excluded. Reads [tick] so the page
  /// redraws it every second even with no sensor update.
  int? get elapsedSec {
    tick.value;
    return session == null ? null : _recorder.elapsedSecAt(_now());
  }

  int? get steps => session?.steps;

  int? get kcal => recording?.kcal;

  int? get averageBpm => recording?.avgBpm;

  /// The workout's peak heart rate so far.
  int? get peakBpm => recording?.peakBpm;

  /// The strap samples of this run, oldest first, for the heart line.
  List<LiveHrSample> get recentSamples => live.value.recentSamples;

  /// The strap heart rate while it is live; null once the newest sample has
  /// aged, so the zone chip clears instead of showing an old reading.
  int? get liveBpm => live.value.isLive ? live.value.bpm : null;

  /// The zone [liveBpm] sits in, 1 to 5, against the maximum and zone starts
  /// of this workout; null without a live reading.
  int? get zone => recording?.zones.model.liveZoneOf(liveBpm);

  /// Minutes spent in the hard zones.
  int get hardMinutes {
    final minutes = recording?.zoneMinutes ?? const <int>[];
    return minutes.skip(hardZoneLow - 1).fold(0, (sum, value) => sum + value);
  }

  /// Pauses the workout.
  Future<void> pause() => _recorder.pauseWithFeedback();

  /// Resumes a paused workout.
  Future<void> resume() => _recorder.resumeWithFeedback();

  /// Asks whether to end the workout.
  void askEnd() => endAsked.value = true;

  /// Closes the question; the workout never stopped recording.
  void keepGoing() => endAsked.value = false;

  /// Ends the workout and opens its summary.
  Future<void> stop() async {
    endAsked.value = false;
    final clientId = _recorder.clientId;
    if (clientId == null || !_recorder.isRunning) return;
    _attachedId = null;
    await _recorder.stopWithFeedback();
    _openSummary(clientId);
  }

  /// Opens the summary when the workout ends elsewhere, as from the
  /// notification's End.
  void _onRecording(WorkoutRecording? value) {
    _zoneFeedback.onRecording(value);
    if (value == null || value.clientId != _attachedId) return;
    if (value.session.state != WorkoutSessionState.finished) return;
    _attachedId = null;
    _openSummary(value.clientId);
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
}
