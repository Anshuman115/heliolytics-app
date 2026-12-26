import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/haptics/workout_haptics.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/data/services/workouts/workout_live_glance.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/modules/live_glance/views/live_glance_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The frames the live glance draws, highest priority first:
///
/// 1. [none] with no recording, and once the workout has finished.
/// 2. [stillQuestion] while the phone asks whether the workout is still going.
/// 3. [paused] while the user has paused the workout.
/// 4. [recording] otherwise.
enum LiveGlanceState { none, stillQuestion, paused, recording }

/// The live workout as a glance: the capsule above the tab bar, the Today
/// hero, and the lock screen card.
///
/// The live screens own the workout, so this controller starts nothing. It
/// reads the recording the phone already holds and the strap's live heart
/// rate, and its actions go to [WorkoutRecorderService] so every live screen
/// changes together.
class LiveGlanceController extends GetxController {
  LiveGlanceController({
    required WorkoutRecorderService recorder,
    required LiveHrService liveHr,
    required BandSessionService band,
    WorkoutLiveGlanceService? glance,
    DateTime Function()? now,
  }) : _recorder = recorder,
       _liveHr = liveHr,
       _band = band,
       _glance = glance,
       _now = now ?? DateTime.now {
    live = Rx<LiveHrState>(_liveHr.state.value);
  }

  /// How often the clock on the glance advances.
  static const Duration tickInterval = Duration(seconds: 1);

  /// The least time between two notifications that differ only in their
  /// signals: each one wakes the phone's notification system.
  static const Duration signalsInterval = Duration(seconds: 5);

  final WorkoutRecorderService _recorder;
  final LiveHrService _liveHr;
  final BandSessionService _band;
  final WorkoutLiveGlanceService? _glance;
  final DateTime Function() _now;

  late final Rx<LiveHrState> live;

  /// The strap's last battery, drawn beside the live run.
  final RxnInt batteryPercent = RxnInt();

  /// Bumped every [tickInterval] while a workout is live, so the clock moves.
  final tick = 0.obs;

  Worker? _liveWorker;
  Worker? _recordingWorker;
  Timer? _ticker;
  WorkoutGlanceSnapshot? _shown;
  DateTime? _shownAt;

  @override
  void onInit() {
    super.onInit();
    _liveWorker = ever(_liveHr.state, (value) => live.value = value);
    _recordingWorker = ever(_recorder.recording, (_) {
      _syncTicker();
      unawaited(_syncGlance());
    });
    _syncTicker();
    unawaited(_loadBattery());
    final glance = _glance;
    if (glance != null) {
      glance.setActionHandler(_onGlanceAction);
      unawaited(_initGlance(glance));
    }
  }

  @override
  void onClose() {
    _ticker?.cancel();
    _ticker = null;
    _liveWorker?.dispose();
    _recordingWorker?.dispose();
    _glance?.setActionHandler(null);
    if (!active) unawaited(_glance?.cancel());
    super.onClose();
  }

  /// True while a workout runs or is paused, without reading the clock.
  ///
  /// A page lays itself out from this, so the one-second tick never reaches it.
  bool get active {
    final current = session;
    return current != null && current.state != WorkoutSessionState.finished;
  }

  /// The page state OpenPencil names, in the documented priority order.
  LiveGlanceState get state {
    tick.value;
    if (!active) return LiveGlanceState.none;
    if (_recorder.asksStillAt(_now())) return LiveGlanceState.stillQuestion;
    if (session?.state == WorkoutSessionState.paused) {
      return LiveGlanceState.paused;
    }
    return LiveGlanceState.recording;
  }

  WorkoutSession? get session => _recorder.session;

  /// The sport the live workout records, or null without a workout.
  String? get sportId => session?.sportId;

  /// The sport family the workout runs, or null without a workout.
  SportFamily? get family => sportById(sportId ?? '')?.family;

  /// True for a sport that draws distance and pace.
  bool get _isDistance => family == SportFamily.distance;

  /// The live screen the workout opens, or null without a workout.
  String? get liveRoute =>
      active ? Routes.liveFor(family ?? SportFamily.other) : null;

  /// True while the server holds an older copy than the phone.
  bool get notSaved => _recorder.notSaved.value;

  /// True while the capsule draws anything: a running or paused workout, or
  /// the Retry row of a finished workout the server has not stored. Reads no
  /// clock, so the one-second tick never reaches a page's layout.
  bool get showing => active || notSaved;

  DateTime? get startedAt => session?.startedAt;

  /// Seconds the workout has run; frozen while paused.
  int get elapsedSec {
    tick.value;
    final current = session;
    if (current == null) return 0;
    if (current.state == WorkoutSessionState.recording) {
      return _recorder.elapsedSecAt(_now());
    }
    return current.elapsedSec ?? 0;
  }

  /// The pace the glance draws, or null for a sport without distance.
  int? get paceSecPerKm {
    if (!_isDistance) return null;
    return _recorder.paceFor(steps: _recorder.needsSteps);
  }

  /// The strap heart rate while it is live, or null before a reading arrives
  /// and once the newest one has aged.
  int? get bpm => live.value.isLive ? live.value.bpm : null;

  int? get avgBpm => _recorder.current?.avgBpm;

  int? get kcal => _recorder.current?.kcal;

  /// Seconds the current pause has lasted, or 0 while running.
  int get pausedSec {
    tick.value;
    final current = session;
    if (current == null || current.state != WorkoutSessionState.paused) {
      return 0;
    }
    for (final pause in current.pauses.reversed) {
      if (pause.endedAt == null) {
        return _now().difference(pause.startedAt).inSeconds;
      }
    }
    return 0;
  }

  /// When the phone last saw movement, or null while finding a fix.
  DateTime? get stillSince => _recorder.current?.stillSince;

  /// Pauses the workout on every live screen.
  Future<void> pause() async {
    await _recorder.pauseWithFeedback();
  }

  /// Resumes the paused workout.
  Future<void> resume() async {
    await _recorder.resumeWithFeedback();
  }

  /// Ends the workout at the moment the phone last saw movement.
  Future<void> endAtStill() async {
    await _recorder.stopAtStillWithFeedback();
  }

  /// True while Retry sends the finished session.
  final RxBool retrying = false.obs;

  /// True when the last Retry ran and the workout is still not saved.
  final RxBool retryFailed = false.obs;

  /// Sends the finished session again after a failed upload. A second tap
  /// while it sends does nothing.
  Future<void> retry() async {
    if (retrying.value) return;
    retrying.value = true;
    retryFailed.value = false;
    try {
      await _recorder.retryUpload();
      retryFailed.value = notSaved;
    } finally {
      retrying.value = false;
    }
  }

  /// Keeps the workout going after the still question.
  void keepGoing() => _recorder.dismissStill();

  void _syncTicker() {
    final running = state != LiveGlanceState.none;
    if (running && _ticker == null) {
      _ticker = Timer.periodic(tickInterval, (_) {
        tick.value++;
        unawaited(_syncGlance());
      });
    } else if (!running) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  Future<void> _initGlance(WorkoutLiveGlanceService glance) async {
    await glance.initialize();
    final pending = await glance.consumePending();
    if (pending != null) await _onGlanceAction(pending);
    await _syncGlance();
  }

  /// The notification's buttons reach the recorder without the in-app
  /// vibration.
  Future<void> _onGlanceAction(WorkoutGlanceAction action) async {
    switch (action) {
      case WorkoutGlanceAction.pause:
        await _recorder.pause();
      case WorkoutGlanceAction.resume:
        await _recorder.resume();
      case WorkoutGlanceAction.endAtStill:
        await _recorder.stopAtStill();
      case WorkoutGlanceAction.keepGoing:
        keepGoing();
    }
  }

  Future<void> _syncGlance() async {
    final glance = _glance;
    if (glance == null) return;
    final snapshot = _glanceSnapshot();
    if (snapshot == null) {
      _shown = null;
      await glance.cancel();
      return;
    }
    final last = _shown;
    if (snapshot.sameAs(last)) return;
    final now = _now();
    final sinceLast = _shownAt == null ? null : now.difference(_shownAt!);
    if (snapshot.mode == last?.mode &&
        sinceLast != null &&
        sinceLast < signalsInterval) {
      return;
    }
    _shown = snapshot;
    _shownAt = now;
    await glance.show(snapshot);
  }

  WorkoutGlanceSnapshot? _glanceSnapshot() {
    tick.value;
    final current = session;
    if (current == null || current.state == WorkoutSessionState.finished) {
      return null;
    }
    final paused = current.state == WorkoutSessionState.paused;
    final mode = _recorder.asksStillAt(_now())
        ? WorkoutGlanceMode.stillQuestion
        : paused
        ? WorkoutGlanceMode.paused
        : WorkoutGlanceMode.recording;
    return WorkoutGlanceSnapshot(
      mode: mode,
      sportName: LiveGlanceCopy.sportName(sportId),
      clock: paused ? LiveGlanceCopy.clock(elapsedSec) : null,
      runningSince: paused
          ? null
          : _now().subtract(Duration(seconds: elapsedSec)),
      signals: LiveGlanceCopy.signals(paceSecPerKm: paceSecPerKm, bpm: bpm),
    );
  }

  Future<void> _loadBattery() async {
    try {
      batteryPercent.value = await _band.savedBattery();
    } catch (error) {
      AppLogger.instance.log(
        'Live glance battery read failed',
        tag: 'workouts',
        error: error,
      );
    }
  }
}
