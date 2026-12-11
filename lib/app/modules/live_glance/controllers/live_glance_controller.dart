import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/core/utils/distance_progress.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_setup_storage.dart';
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
    DateTime Function()? now,
  }) : _recorder = recorder,
       _liveHr = liveHr,
       _setupStorage = setupStorage,
       _band = band,
       _now = now ?? DateTime.now {
    live = Rx<LiveHrState>(_liveHr.state.value);
  }

  /// How often the clock on the glance advances.
  static const Duration tickInterval = Duration(seconds: 1);

  final WorkoutRecorderService _recorder;
  final LiveHrService _liveHr;
  final WorkoutSetupStorage _setupStorage;
  final BandSessionService _band;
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
  String? _setupSportId;

  @override
  void onInit() {
    super.onInit();
    _liveWorker = ever(_liveHr.state, (value) => live.value = value);
    _recordingWorker = ever(_recorder.recording, (_) {
      unawaited(_readSetup());
      _syncTicker();
    });
    _syncTicker();
    unawaited(load());
  }

  @override
  void onClose() {
    _ticker?.cancel();
    _ticker = null;
    _liveWorker?.dispose();
    _recordingWorker?.dispose();
    super.onClose();
  }

  /// Reads the goal the run was started with and the strap's battery.
  Future<void> load() async {
    await Future.wait<void>([_readSetup(), _loadBattery()]);
  }

  /// The page state Pen names, in the documented priority order.
  LiveGlanceState get state {
    tick.value;
    final current = session;
    if (current == null || current.state == WorkoutSessionState.finished) {
      return LiveGlanceState.none;
    }
    if (_recorder.asksStillAt(_now())) return LiveGlanceState.stillQuestion;
    if (current.state == WorkoutSessionState.paused) {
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
  String? get liveRoute {
    final current = session;
    if (current == null || current.state == WorkoutSessionState.finished) {
      return null;
    }
    return Routes.liveFor(family ?? SportFamily.other);
  }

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

  /// The newest strap heart rate, or null before a reading arrives.
  int? get bpm => live.value.bpm;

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

  /// Keeps the workout going after the still question.
  void keepGoing() => _recorder.dismissStill();

  void _syncTicker() {
    final running = state != LiveGlanceState.none;
    if (running && _ticker == null) {
      _ticker = Timer.periodic(tickInterval, (_) => tick.value++);
    } else if (!running) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  Future<void> _readSetup() async {
    final id = session?.sportId;
    if (id == null) {
      _setupSportId = null;
      _setup.value = null;
      return;
    }
    if (id == _setupSportId) return;
    _setupSportId = id;
    try {
      _setup.value = await _setupStorage.read(id);
    } catch (error) {
      _setup.value = null;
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
