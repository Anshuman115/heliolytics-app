import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/core/utils/distance_progress.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_live_glance.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_setup_storage.dart';
import 'package:heliolytics/app/modules/live_glance/views/live_glance_copy.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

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
    required WorkoutSetupStorage setupStorage,
    required BandSessionService band,
    WorkoutLiveGlanceService? glance,
    DateTime Function()? now,
  }) : _recorder = recorder,
       _liveHr = liveHr,
       _setupStorage = setupStorage,
       _band = band,
       _glance = glance,
       _now = now ?? DateTime.now {
    live = Rx<LiveHrState>(_liveHr.state.value);
  }

  /// How often the clock on the glance advances.
  static const Duration tickInterval = Duration(seconds: 1);

  final WorkoutRecorderService _recorder;
  final LiveHrService _liveHr;
  final WorkoutSetupStorage _setupStorage;
  final BandSessionService _band;
  final WorkoutLiveGlanceService? _glance;
  final DateTime Function() _now;

  late final Rx<LiveHrState> live;

  final Rxn<WorkoutSetup> _setup = Rxn<WorkoutSetup>();

  /// The strap's last battery, drawn beside the live run.
  final RxnInt batteryPercent = RxnInt();

  /// Bumped every [tickInterval] while a workout is live, so the clock moves.
  final tick = 0.obs;

  Worker? _liveWorker;
  Worker? _recordingWorker;
  Timer? _ticker;

  /// Bumped when the workout changes or the controller closes, so a pending
  /// setup read can never publish an older workout's goal.
  int _setupGeneration = 0;

  /// The workout whose goal was read, by client id.
  String? _setupLoadedFor;

  /// The workout a setup read is in flight for, by client id.
  String? _setupReadingFor;

  @override
  void onInit() {
    super.onInit();
    _liveWorker = ever(_liveHr.state, (value) => live.value = value);
    _recordingWorker = ever(_recorder.recording, (_) {
      unawaited(_readSetup());
      _syncTicker();
      unawaited(_syncGlance());
    });
    _syncTicker();
    unawaited(load());
    final glance = _glance;
    if (glance != null) {
      glance.setActionHandler(_onGlanceAction);
      unawaited(_initGlance(glance));
    }
  }

  @override
  void onClose() {
    _setupGeneration++;
    _ticker?.cancel();
    _ticker = null;
    _liveWorker?.dispose();
    _recordingWorker?.dispose();
    _glance?.setActionHandler(null);
    if (!active) unawaited(_glance?.cancel());
    super.onClose();
  }

  /// Reads the goal the run was started with and the strap's battery.
  Future<void> load() async {
    await Future.wait<void>([_readSetup(), _loadBattery()]);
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

  /// Metres done so far, from steps while the fix is weak or absent.
  int? get _distanceM {
    if (!_isDistance) return null;
    return _recorder.distanceFor(steps: _recorder.needsSteps);
  }

  /// The distance goal in metres, or null without one.
  int? get goalDistanceM {
    if (!_isDistance) return null;
    return _setup.value?.distanceGoalM;
  }

  DistanceProgress get _distanceProgress =>
      DistanceProgress(distanceM: _distanceM, goalM: goalDistanceM);

  /// Whole kilometres done.
  int get kmDone => _distanceProgress.kmDone;

  /// Whole kilometres in the goal, or null without a distance goal.
  int? get kmGoal => _distanceProgress.kmGoal;

  /// Metres left of the goal, or null without a distance goal.
  int? get kmToGoM => _distanceProgress.kmToGoM;

  /// How much of the goal is done, from 0 to 1, or null without a goal.
  double? get progress => _distanceProgress.progress;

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
    await _recorder.pause();
  }

  /// Resumes the paused workout.
  Future<void> resume() async {
    await _recorder.resume();
  }

  /// Marks a lap at the current distance.
  Future<void> lap() async {
    await _recorder.lap();
  }

  /// Ends the workout at the moment the phone last saw movement.
  Future<void> endAtStill() async {
    await _recorder.stopAtStill();
  }

  /// Sends the finished session again after a failed upload.
  Future<void> retry() => _recorder.retryUpload();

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

  Future<void> _onGlanceAction(WorkoutGlanceAction action) async {
    switch (action) {
      case WorkoutGlanceAction.pause:
        await pause();
      case WorkoutGlanceAction.resume:
        await resume();
      case WorkoutGlanceAction.lap:
        await lap();
      case WorkoutGlanceAction.endAtStill:
        await endAtStill();
      case WorkoutGlanceAction.keepGoing:
        keepGoing();
    }
  }

  Future<void> _syncGlance() async {
    final glance = _glance;
    if (glance == null) return;
    final snapshot = _glanceSnapshot();
    if (snapshot == null) {
      await glance.cancel();
      return;
    }
    await glance.show(snapshot);
  }

  WorkoutGlanceSnapshot? _glanceSnapshot() {
    tick.value;
    final current = session;
    if (current == null || current.state == WorkoutSessionState.finished) {
      return null;
    }
    final mode = _recorder.asksStillAt(_now())
        ? WorkoutGlanceMode.stillQuestion
        : current.state == WorkoutSessionState.paused
        ? WorkoutGlanceMode.paused
        : WorkoutGlanceMode.recording;
    return WorkoutGlanceSnapshot(
      mode: mode,
      sportName: LiveGlanceCopy.sportName(sportId),
      clock: LiveGlanceCopy.clock(elapsedSec),
      signals: LiveGlanceCopy.signals(
        paceSecPerKm: paceSecPerKm,
        bpm: bpm,
        kmToGoM: null,
      ),
    );
  }

  /// Reads the goal the workout was started with.
  ///
  /// The read is keyed by the workout's client id, so a later workout never
  /// takes an older workout's goal, and two runs of the same sport each read
  /// their own setup. Only a successful read marks the workout loaded, so a
  /// failed read is retried on the next recording change.
  Future<void> _readSetup() async {
    final value = _recorder.current;
    if (value == null) {
      _setupGeneration++;
      _setupLoadedFor = null;
      _setupReadingFor = null;
      _setup.value = null;
      return;
    }
    final id = value.clientId;
    if (id == _setupLoadedFor) return;
    if (id == _setupReadingFor) return;
    final generation = ++_setupGeneration;
    _setupReadingFor = id;
    _setupLoadedFor = null;
    _setup.value = null;
    try {
      final setup = await _setupStorage.read(value.session.sportId);
      if (generation != _setupGeneration) return;
      _setup.value = setup;
      _setupLoadedFor = id;
      _setupReadingFor = null;
    } catch (error) {
      if (generation != _setupGeneration) return;
      _setupReadingFor = null;
      AppLogger.instance.log(
        'Live glance setup read failed',
        tag: 'workouts',
        error: error,
      );
    }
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
