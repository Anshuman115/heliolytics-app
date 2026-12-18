import 'dart:async';
import 'dart:math' as math;

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_setup_storage.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The mode a live workout runs, from the sport family and its setup.
enum LiveMode {
  /// A distance sport started on an interval plan.
  runIntervals,

  /// A gym or home cardio machine: heart rate against a target zone.
  indoorCardio,

  /// Strength with rests between sets, so the frame shows the rest left.
  strengthRest,

  /// Strength without a set plan, so the frame shows the running set.
  strengthSet,

  /// Rounds of work and rest.
  hiit,

  /// A quiet session timed in minutes.
  mindBody,

  /// A game split into periods.
  games,
}

/// The Live · modes frames OpenPencil draws, highest priority first:
///
/// 1. [strapAway] while the strap is not connected.
/// 2. [mindBodyDimmed] while a mind and body session has dimmed the screen.
/// 3. [strengthLog] while the reps and weight sheet is open.
/// 4. [strengthRest] while a strength plan's rest runs.
/// 5. [strengthSet] while a strength set runs.
/// 6. [runIntervals], [indoorCardio], [hiit], [games] and [mindBody] by mode.
enum LiveModesState {
  strapAway,
  mindBodyDimmed,
  strengthLog,
  strengthRest,
  strengthSet,
  runIntervals,
  indoorCardio,
  hiit,
  mindBody,
  games,
}

/// Workouts › Live · modes: a workout in progress of any mode but distance.
///
/// Live heart rate comes from the strap, the plan from the Ready setup and the
/// phone values from [WorkoutRecorderService], the same recorder the Live ·
/// distance screen runs. The recorder owns the workout and its upload path:
/// reopening this page attaches to the running workout instead of starting a
/// new one, and a failed upload shows [notSaved] until [retry] succeeds.
class LiveModesController extends GetxController {
  LiveModesController({
    required this.sport,
    required WorkoutRecorderService recorder,
    required LiveHrService liveHr,
    required BandSessionService band,
    required WorkoutSetupStorage setupStorage,
    required NotesService notes,
    DateTime Function()? now,
    Timer Function(Duration, void Function())? timer,
    void Function(String id, {bool local})? openSummary,
  }) : _recorder = recorder,
       _liveHr = liveHr,
       _band = band,
       _setupStorage = setupStorage,
       _notes = notes,
       _now = now ?? DateTime.now,
       _newTimer = timer ?? Timer.new,
       _openSummary = openSummary ?? _defaultOpenSummary {
    setup = Rx<WorkoutSetup>(WorkoutSetup.defaultsFor(sport));
    live = Rx<LiveHrState>(_liveHr.state.value);
    dayKey = todayDayKey(now: _now());
  }

  /// How often the countdowns recompute.
  static const Duration tickInterval = Duration(seconds: 1);

  /// How long a lit mind and body screen waits before dimming.
  static const Duration dimDelay = Duration(seconds: 10);

  /// Seconds one tap on the rest button adds.
  static const int restExtensionSec = 30;

  /// The lowest zone OpenPencil counts as Hard.
  static const int hardZoneLow = 4;

  /// The sport this workout records.
  final Sport sport;

  final WorkoutRecorderService _recorder;
  final LiveHrService _liveHr;
  final BandSessionService _band;
  final WorkoutSetupStorage _setupStorage;
  final NotesService _notes;
  final DateTime Function() _now;
  final Timer Function(Duration, void Function()) _newTimer;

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
  final dimmed = false.obs;
  final logOpen = false.obs;
  final logReps = RxnInt();
  final logKg = RxnInt();
  final restAddedSec = 0.obs;

  /// Bumped every [tickInterval] so the countdowns redraw.
  final tick = 0.obs;

  Worker? _liveWorker;
  Worker? _dimWorker;
  Worker? _recordingWorker;
  Worker? _setupWorker;
  Worker? _statusWorker;
  Timer? _dimTimer;
  bool _closed = false;
  DateTime? _restSkippedAt;
  int _hiitSkippedSec = 0;

  @override
  void onInit() {
    super.onInit();
    _liveWorker = ever(_liveHr.state, (value) {
      live.value = value;
      _syncDimTimer();
    });
    _dimWorker = ever(dimmed, (_) => _syncDimTimer());
    _recordingWorker = ever(_recorder.recording, (_) => _syncDimTimer());
    _setupWorker = ever(setup, (_) => _syncDimTimer());
    _statusWorker = ever(status, (_) => _syncDimTimer());
    unawaited(load());
  }

  @override
  void onClose() {
    if (_closed) return;
    _closed = true;
    _cancelDimTimer();
    _liveWorker?.dispose();
    _dimWorker?.dispose();
    _recordingWorker?.dispose();
    _setupWorker?.dispose();
    _statusWorker?.dispose();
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

  /// Starts the recording, reads the setup, then the strap battery and the
  /// day's notes in parallel.
  Future<void> load() async {
    _cancelDimTimer();
    status.value = LoadStatus.loading;
    setup.value = await _readSetup();
    final WorkoutRecording started;
    try {
      started = await _recorder.startOrAttach(sport.id);
      await _recorder.setPlan(_sessionPlan(started));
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
      startLive(),
      _loadBattery(),
      _loadNotes(),
      _recorder.push(),
    ]);
    status.value = LoadStatus.ready;
    _syncDimTimer();
  }

  /// The mode this workout runs, from the sport family and its setup.
  LiveMode get mode => switch (sport.family) {
    SportFamily.distance => LiveMode.runIntervals,
    SportFamily.indoorCardio => LiveMode.indoorCardio,
    SportFamily.strengthIntervals =>
      sport.id == 'hiit'
          ? LiveMode.hiit
          : setup.value.strengthMode == StrengthMode.plan
          ? LiveMode.strengthRest
          : LiveMode.strengthSet,
    SportFamily.mindBody => LiveMode.mindBody,
    SportFamily.games => LiveMode.games,
    SportFamily.other => LiveMode.indoorCardio,
  };

  /// The page state OpenPencil names, in the documented priority order.
  LiveModesState get state {
    if (strapAway) return LiveModesState.strapAway;
    switch (mode) {
      case LiveMode.runIntervals:
        return LiveModesState.runIntervals;
      case LiveMode.indoorCardio:
        return LiveModesState.indoorCardio;
      case LiveMode.hiit:
        return LiveModesState.hiit;
      case LiveMode.games:
        return LiveModesState.games;
      case LiveMode.mindBody:
        return dimmed.value
            ? LiveModesState.mindBodyDimmed
            : LiveModesState.mindBody;
      case LiveMode.strengthRest:
      case LiveMode.strengthSet:
        if (logOpen.value) return LiveModesState.strengthLog;
        return restLeftSec > 0
            ? LiveModesState.strengthRest
            : LiveModesState.strengthSet;
    }
  }

  /// The hand-note slot of the current frame, when the server computes it.
  ///
  /// The dimmed, log sheet and strap frames are fixed copies in the view.
  String? get noteSlot => switch (state) {
    LiveModesState.runIntervals => 'workouts.live-modes.00-run-intervals',
    LiveModesState.indoorCardio => 'workouts.live-modes.01-indoor-cardio',
    LiveModesState.strengthRest => 'workouts.live-modes.02-strength-rest-timer',
    LiveModesState.hiit => 'workouts.live-modes.04-hiit-timer',
    LiveModesState.games => 'workouts.live-modes.06-games-periods',
    LiveModesState.strapAway => 'workouts.live-modes.07-strap-away',
    LiveModesState.strengthSet => 'workouts.live-modes.08-strength-set-clock',
    LiveModesState.mindBody => 'workouts.live-modes.09-mind-and-body-lit',
    LiveModesState.mindBodyDimmed || LiveModesState.strengthLog => null,
  };

  /// The server's hand note for the current frame, or null when it has none.
  String? get note {
    final slot = noteSlot;
    return slot == null ? null : dayNotes.value?.text(slot);
  }

  WorkoutRecording? get recording => _recorder.current;

  WorkoutSession? get session => _recorder.session;

  /// The id the workout is stored under; empty until the recording starts.
  String get clientId => _recorder.clientId ?? '';

  WorkoutSessionState? get sessionState => session?.state;

  /// True when the strap is not streaming, so the screen shows the strap
  /// away frame and pauses every heart-rate value.
  bool get strapAway =>
      live.value.phase == LiveHrPhase.idle ||
      live.value.phase == LiveHrPhase.stale;

  /// True when the sport records a route.
  bool get usesGps => sport.gps && setup.value.outdoor;

  int? get gpsAccuracyM => recording?.gpsAccuracyM;

  /// Seconds the workout has run, pauses excluded. Reads [tick] so the page
  /// redraws it every second even with no sensor update.
  int? get elapsedSec =>
      session == null ? null : _recorder.elapsedSecAt(_clockNow);

  /// Now, read through [tick] so time-based values redraw once a second.
  DateTime get _clockNow {
    tick.value;
    return _now();
  }

  int? get distanceM => session?.distanceM;

  double? get distanceKm {
    final metres = distanceM;
    return metres == null ? null : metres / 1000;
  }

  int? get paceSecPerKm => session?.paceSecPerKm;

  int? get avgPaceSecPerKm => recording?.avgPaceSecPerKm;

  int? get steps => session?.steps;

  int? get kcal => recording?.kcal;

  int? get averageBpm => recording?.avgBpm;

  /// The workout's peak heart rate so far.
  int? get peakBpm => recording?.peakBpm;

  /// The heart rate when the workout started.
  int? get startBpm => recording?.startBpm;

  /// Minutes spent in zones 1 to 5, in order.
  List<int> get zoneMinutes => recording?.zoneMinutes ?? const <int>[];

  /// The newest strap heart rate, kept after it ages.
  int? get bpm => live.value.bpm;

  /// The strap samples of this run, oldest first, for the heart line.
  List<LiveHrSample> get recentSamples => live.value.recentSamples;

  /// The strap heart rate while it is live; null once the newest sample has
  /// aged, so the zone chip clears instead of showing an old reading.
  int? get liveBpm => live.value.isLive ? live.value.bpm : null;

  /// The zone [liveBpm] sits in, 1 to 5, against the maximum and zone starts
  /// the workout started with; null without a live reading.
  int? get zone => _recorder.current?.zones.model.liveZoneOf(liveBpm);

  /// The exercise the strength plan runs.
  String? get exercise => session?.plan?.exercise ?? recording?.exercise;

  /// The drops [toBpm] from [fromBpm]; null when either is missing.
  static int? dropFrom(int? fromBpm, int? toBpm) {
    if (fromBpm == null || toBpm == null) return null;
    final drop = fromBpm - toBpm;
    return drop < 0 ? 0 : drop;
  }

  /// Minutes spent in zones [low] to [high], both from 1.
  static int zoneMinutesIn(
    List<int> zoneMinutes, {
    required int? low,
    required int? high,
  }) {
    if (low == null || high == null || zoneMinutes.isEmpty) return 0;
    final from = low < 1 ? 1 : low;
    final to = high > zoneMinutes.length ? zoneMinutes.length : high;
    var total = 0;
    for (var zone = from; zone <= to; zone++) {
      total += zoneMinutes[zone - 1];
    }
    return total;
  }

  // Interval plan.

  int? get repCount => setup.value.intervalReps;

  int? get repDistanceM => setup.value.intervalRepDistanceM;

  int? get repSec => setup.value.intervalRepSec;

  int? get intervalRestSec => setup.value.intervalRestSec;

  /// The reps already marked, from the rep events.
  int get repsDone => _eventsOf(WorkoutEventType.rep).length;

  /// The rep in progress, from 1.
  int get currentRep => repsDone + 1;

  /// The metres left of the rep in progress, from the plan's rep distance.
  int? get repDistanceLeftM {
    final target = repDistanceM;
    if (target == null || target <= 0) return null;
    final into = (distanceM ?? 0) - repsDone * target;
    final left = target - into;
    return left < 0 ? 0 : (left > target ? target : left);
  }

  /// The pace of the rep in progress.
  int? get repPaceSecPerKm => session?.paceSecPerKm;

  /// The average pace of the workout so far.
  int? get repAvgPaceSecPerKm => recording?.avgPaceSecPerKm;

  // Indoor cardio plan.

  /// The lowest zone the session targets.
  int? get targetZoneLow => setup.value.zoneLow;

  /// The highest zone the session targets.
  int? get targetZoneHigh => setup.value.zoneHigh;

  /// Minutes so far inside the target zone range.
  int get inZoneMinutes =>
      zoneMinutesIn(zoneMinutes, low: targetZoneLow, high: targetZoneHigh);

  /// The target time in whole minutes.
  int get zoneGoalMinutes => (setup.value.timeSec ?? 0) ~/ 60;

  // Strength plan.

  int? get setsTotal => session?.plan?.sets ?? setup.value.strengthSets;

  int? get setRestSec => session?.plan?.restSec ?? setup.value.strengthRestSec;

  int get setsDone => _eventsOf(WorkoutEventType.set).length;

  /// The set in progress or next, from 1.
  int get currentSet => setsDone + 1;

  List<WorkoutSessionEvent> get _setEvents => _eventsOf(WorkoutEventType.set);

  /// Each finished set's number, length, reps and weight, oldest first.
  List<({int n, int? durationSec, int? reps, int? kg})> get setRows => [
    for (final event in _setEvents)
      (
        n: event.n,
        durationSec: event.durationSec,
        reps: event.reps,
        kg: event.kg,
      ),
  ];

  /// Reps in the last saved set.
  int? get lastSetReps => _setEvents.isEmpty ? null : _setEvents.last.reps;

  /// Weight of the last saved set.
  int? get lastSetKg => _setEvents.isEmpty ? null : _setEvents.last.kg;

  /// When the rest after the last set started, or null before any set.
  DateTime? get restStart => _setEvents.isEmpty ? null : _setEvents.last.at;

  /// Seconds left of the rest after the last set, 0 when none runs.
  int get restLeftSec => _restSkippedAt != null
      ? 0
      : restLeftSecAt(
          _clockNow,
          restStart: restStart,
          restSec: setRestSec,
          addedSec: restAddedSec.value,
        );

  /// Ends the rest early, so the next set starts now.
  void skipRest() {
    if (restLeftSec <= 0) return;
    _restSkippedAt = _now();
  }

  /// Adds [restExtensionSec] to the running rest.
  void extendRest() => restAddedSec.value += restExtensionSec;

  /// Seconds the current set has run, from the rest that follows the last set
  /// or from the workout start.
  int get setElapsedSec => setElapsedSecAt(
    _clockNow,
    startedAt: session?.startedAt,
    lastSetAt: restStart,
    restSec: setRestSec,
    skippedAt: _restSkippedAt,
  );

  /// The drop from the last recorded set or round peak, else the workout's
  /// peak.
  int? get downFromPeakBpm => dropFrom(lastRoundPeakBpm ?? peakBpm, bpm);

  /// Opens the reps and weight sheet with the last set's values.
  void openLog() {
    final reps = lastSetReps ?? session?.plan?.reps;
    final kg = lastSetKg;
    logReps.value = reps;
    logKg.value = kg;
    logOpen.value = true;
  }

  /// Closes the sheet without saving.
  void closeLog() => logOpen.value = false;

  void setLogReps(int reps) {
    if (reps >= 0) logReps.value = reps;
  }

  void setLogKg(int kg) {
    if (kg >= 0) logKg.value = kg;
  }

  // HIIT plan.

  int? get hiitRounds => setup.value.hiitRounds;

  int? get hiitWorkSec => setup.value.hiitWorkSec;

  int? get hiitRestSec => setup.value.hiitRestSec;

  /// One work plus rest round in seconds, at least one.
  int get hiitCycleSec => math.max(1, (hiitWorkSec ?? 0) + (hiitRestSec ?? 0));

  /// Seconds the plan has run, counting the intervals passed over.
  int get _hiitElapsedSec => (elapsedSec ?? 0) + _hiitSkippedSec;

  /// The round in progress, from 1, capped at [hiitRounds].
  int get hiitRound =>
      hiitRoundAt(_hiitElapsedSec, cycleSec: hiitCycleSec, rounds: hiitRounds);

  /// Seconds left of the work interval, 0 during a rest.
  int get hiitWorkLeftSec => hiitWorkLeftSecAt(
    _hiitElapsedSec,
    cycleSec: hiitCycleSec,
    workSec: hiitWorkSec,
  );

  /// Seconds left of the rest interval, 0 during work.
  int get hiitRestLeftSec => hiitRestLeftSecAt(
    _hiitElapsedSec,
    cycleSec: hiitCycleSec,
    workSec: hiitWorkSec,
  );

  /// Jumps to the next work or rest interval.
  void skipInterval() {
    final left = hiitWorkLeftSec > 0 ? hiitWorkLeftSec : hiitRestLeftSec;
    if (left > 0) {
      _hiitSkippedSec += left;
    }
  }

  /// The peak heart rate of each finished round, oldest first.
  List<WorkoutRoundPeak> get roundPeaks =>
      session?.peakHrByRound ?? const <WorkoutRoundPeak>[];

  /// The peak of the last finished round.
  int? get lastRoundPeakBpm => roundPeaks.isEmpty ? null : roundPeaks.last.bpm;

  // Mind and body plan.

  /// The target session time in whole minutes.
  int get mindTargetMinutes => (setup.value.mindTimeSec ?? 0) ~/ 60;

  /// The drop since the workout started.
  int? get bpmDownFromStart => dropFrom(startBpm, bpm);

  bool get quietStrap => setup.value.quietStrap;

  /// Dims the screen for the rest of the session.
  void dim() {
    _cancelDimTimer();
    dimmed.value = true;
  }

  /// Lights the screen again after a tap and restarts the dim timer.
  void wake() {
    dimmed.value = false;
    _syncDimTimer();
  }

  /// True while a lit mind and body session should schedule the dim timer.
  bool get _shouldDimAutomatically {
    if (_closed || mode != LiveMode.mindBody) return false;
    if (status.value != LoadStatus.ready) return false;
    if (state != LiveModesState.mindBody) return false;
    final current = sessionState;
    return current != null &&
        current != WorkoutSessionState.paused &&
        current != WorkoutSessionState.finished;
  }

  void _syncDimTimer() {
    _cancelDimTimer();
    if (!_shouldDimAutomatically) return;
    _dimTimer = _newTimer(dimDelay, _onDimElapsed);
  }

  void _cancelDimTimer() {
    _dimTimer?.cancel();
    _dimTimer = null;
  }

  void _onDimElapsed() {
    _dimTimer = null;
    if (_shouldDimAutomatically) dim();
  }

  // Games plan.

  PeriodSplit? get periodSplit => setup.value.gameSplit;

  int? get periodMinutes => setup.value.periodMin;

  int? get breakMinutes => setup.value.breakMin;

  /// Periods in the session, or null when the split does not fix a count.
  int? get periodCount => switch (periodSplit) {
    PeriodSplit.halves => 2,
    PeriodSplit.quarters => 4,
    PeriodSplit.periods || null => null,
  };

  DateTime? get periodStart {
    final periods = _eventsOf(WorkoutEventType.period);
    return periods.isEmpty ? null : periods.last.at;
  }

  /// The period in progress, from 1.
  int get currentPeriod {
    final periods = _eventsOf(WorkoutEventType.period);
    return periods.isEmpty ? 1 : periods.last.n;
  }

  /// Seconds left of the period in progress.
  int get periodLeftSec => periodLeftSecAt(
    _clockNow,
    periodStart: periodStart ?? session?.startedAt,
    periodSec: (periodMinutes ?? 0) * 60,
  );

  /// The session's effort score.
  int? get effort => session?.effort;

  /// Minutes spent in the hard zones.
  int get hardMinutes =>
      zoneMinutesIn(zoneMinutes, low: hardZoneLow, high: zoneMinutes.length);

  /// Seconds left of the rest that started at [restStart].
  static int restLeftSecAt(
    DateTime now, {
    required DateTime? restStart,
    required int? restSec,
    int addedSec = 0,
  }) {
    if (restStart == null || restSec == null || restSec <= 0) return 0;
    final left = restSec + addedSec - now.difference(restStart).inSeconds;
    return left < 0 ? 0 : left;
  }

  /// Seconds the set after [lastSetAt] and its rest has run.
  static int setElapsedSecAt(
    DateTime now, {
    required DateTime? startedAt,
    required DateTime? lastSetAt,
    required int? restSec,
    DateTime? skippedAt,
  }) {
    DateTime? start;
    if (skippedAt != null &&
        (lastSetAt == null || skippedAt.isAfter(lastSetAt))) {
      start = skippedAt;
    } else if (lastSetAt != null) {
      start = lastSetAt.add(Duration(seconds: restSec ?? 0));
    } else {
      start = startedAt;
    }
    if (start == null) return 0;
    final elapsed = now.difference(start).inSeconds;
    return elapsed < 0 ? 0 : elapsed;
  }

  /// The round a HIIT session is in at [elapsedSec], from 1.
  static int hiitRoundAt(int elapsedSec, {required int cycleSec, int? rounds}) {
    final round = elapsedSec ~/ cycleSec + 1;
    if (rounds != null && round > rounds) return rounds;
    return round;
  }

  /// Seconds left of a HIIT work interval at [elapsedSec], 0 during rest.
  static int hiitWorkLeftSecAt(
    int elapsedSec, {
    required int cycleSec,
    required int? workSec,
  }) {
    if (workSec == null || workSec <= 0) return 0;
    final into = elapsedSec % cycleSec;
    return into >= workSec ? 0 : workSec - into;
  }

  /// Seconds left of a HIIT rest interval at [elapsedSec], 0 during work.
  static int hiitRestLeftSecAt(
    int elapsedSec, {
    required int cycleSec,
    required int? workSec,
  }) {
    final into = elapsedSec % cycleSec;
    if (into < (workSec ?? 0)) return 0;
    return cycleSec - into;
  }

  /// Seconds left of a period that started at [periodStart].
  static int periodLeftSecAt(
    DateTime now, {
    required DateTime? periodStart,
    required int? periodSec,
  }) {
    if (periodStart == null || periodSec == null || periodSec <= 0) return 0;
    final left = periodSec - now.difference(periodStart).inSeconds;
    return left < 0 ? 0 : left;
  }

  /// Pauses the workout.
  Future<void> pause() async {
    _cancelDimTimer();
    logOpen.value = false;
    await _recorder.pause();
  }

  /// Resumes a paused workout.
  Future<void> resume() async {
    await _recorder.resume();
    _syncDimTimer();
  }

  /// Marks a lap.
  Future<void> lap() async {
    await _recorder.lap();
  }

  /// Ends the workout, then opens its summary: the served detail when the
  /// upload is saved, else the phone's copy.
  Future<void> stop() async {
    _cancelDimTimer();
    await _recorder.stop();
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

  /// Marks a finished rep in an interval plan.
  Future<void> markRep() async {
    await _recorder.mark(WorkoutEventType.rep);
  }

  /// Saves the sheet's reps and weight as a finished set.
  Future<void> saveSet() async {
    final durationSec = setElapsedSec;
    await _recorder.mark(
      WorkoutEventType.set,
      reps: logReps.value,
      kg: logKg.value,
      durationSec: durationSec > 0 ? durationSec : null,
    );
    logOpen.value = false;
    restAddedSec.value = 0;
    _restSkippedAt = null;
  }

  /// Records a set finished without logging its reps.
  Future<void> skipSet() async {
    final durationSec = setElapsedSec;
    await _recorder.mark(
      WorkoutEventType.set,
      durationSec: durationSec > 0 ? durationSec : null,
    );
    logOpen.value = false;
    restAddedSec.value = 0;
    _restSkippedAt = null;
  }

  /// Ends the period in progress and starts the next one, or ends the workout
  /// after the last period.
  Future<void> endPeriod() async {
    final count = periodCount;
    if (count != null && currentPeriod >= count) {
      await stop();
      return;
    }
    await _recorder.mark(WorkoutEventType.period);
  }

  /// Uploads the current session again after a failed upload.
  Future<void> retry() => _recorder.retryUpload();

  List<WorkoutSessionEvent> get _events =>
      session?.events ?? const <WorkoutSessionEvent>[];

  List<WorkoutSessionEvent> _eventsOf(WorkoutEventType type) => [
    for (final event in _events)
      if (event.type == type) event,
  ];

  /// The plan the session follows, built from the mode and the setup.
  WorkoutSessionPlan? _sessionPlan(WorkoutRecording recording) {
    final value = setup.value;
    return switch (mode) {
      LiveMode.strengthRest || LiveMode.strengthSet => WorkoutSessionPlan(
        sets: value.strengthSets,
        restSec: value.strengthRestSec,
        exercise: recording.exercise,
      ),
      LiveMode.runIntervals => WorkoutSessionPlan(
        reps: value.intervalReps,
        restSec: value.intervalRestSec,
      ),
      LiveMode.indoorCardio ||
      LiveMode.hiit ||
      LiveMode.mindBody ||
      LiveMode.games => null,
    };
  }

  /// True while the server holds an older copy than the phone.
  RxBool get notSaved => _recorder.notSaved;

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
}
