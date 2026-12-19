import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/interval_plan.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/models/strap_battery_status.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_location_permission.dart';
import 'package:heliolytics/app/data/services/workouts/workout_plans_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_setup_storage.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The Ready screen states OpenPencil draws, named after its rows.
enum ReadyPageState {
  distanceGoal,
  timeGoal,
  heartRateZoneGoal,
  runIntervals,
  strengthPlan,
  hiitTimed,
  gamePeriods,
  indoorOutdoorOff,
  lastTimeFigures,
  strapNotConnected,
  loadingSavedPlans,
  error,
  offline,
  locationOff,
  saveIntervalsSheet,
  savingIntervals,
  intervalsSaved,
  saveFailed,
  mindAndBody,
  hiitEveryMinute,
  strapBatteryLow,
  planLimit,
}

/// What the save-plan sheet is doing.
enum ReadySaveStage { closed, naming, saving, saved, failed }

/// One figure the LAST TIME card can show.
enum LastTimeFigure {
  time,
  distance,
  pace,
  averageBpm,
  peakBpm,
  lowBpm,
  calories,
  sets,
  rounds,
}

/// The Workouts Ready screen for one sport.
///
/// State priority, highest first:
/// 1. [ReadyPageState.saveFailed], [ReadyPageState.savingIntervals],
///    [ReadyPageState.planLimit], [ReadyPageState.saveIntervalsSheet],
///    [ReadyPageState.intervalsSaved] while the interval save flow runs.
/// 2. [ReadyPageState.loadingSavedPlans] while the plans and the last workout
///    are both still loading.
/// 3. [ReadyPageState.error] when both of those loads failed.
/// 4. [ReadyPageState.offline] while the screen shows a saved copy.
/// 5. [ReadyPageState.locationOff] when an outdoor sport has no location
///    permission.
/// 6. [ReadyPageState.strapNotConnected] when live heart rate is not running.
/// 7. [ReadyPageState.strapBatteryLow] when the connected strap reports 20 %
///    or less and is not charging.
/// 8. The sport family's own frame: mind and body, game periods, HIIT every
///    minute, HIIT timed, strength plan, run intervals, zone goal, time goal,
///    distance goal outdoors, distance goal with Outdoor off, and finally the
///    no-goal frame.
class ReadyController extends GetxController {
  ReadyController({
    required this.sport,
    required ActivitiesService activities,
    required WorkoutPlansService plans,
    required WorkoutSetupStorage setupStorage,
    required NotesService notes,
    required LiveHrService liveHr,
    required BandSessionService band,
    required ConnectivityState connectivity,
    required HrZonesService hrZones,
    DateTime Function()? now,
    Future<bool> Function()? locationAllowed,
    Future<bool> Function()? requestLocationPermission,
  }) : _activities = activities,
       _plans = plans,
       _setupStorage = setupStorage,
       _notes = notes,
       _liveHr = liveHr,
       _band = band,
       _connectivity = connectivity,
       _hrZones = hrZones,
       _now = now ?? DateTime.now,
       _locationAllowed = locationAllowed ?? _defaultLocationAllowed,
       _requestLocationPermission =
           requestLocationPermission ?? _defaultRequestLocationPermission {
    setup = Rx<WorkoutSetup>(WorkoutSetup.defaultsFor(sport));
    live = Rx<LiveHrState>(_liveHr.state.value);
    dayKey = todayDayKey(now: _now());
  }

  /// The most saved interval plans the server keeps.
  static const int planLimit = 10;

  /// The battery level at or below which the strap warning shows.
  static const int batteryLowPercent = 20;

  static const int distanceStepM = 250;
  static const int distanceMinM = 2000;
  static const int distanceMaxM = 100000;

  static const int timeStepSec = 300;
  static const int timeMinSec = 300;
  static const int timeMaxSec = 14400;

  static const int mindStepSec = 300;
  static const int mindMinSec = 300;
  static const int mindMaxSec = 3600;

  static const int intervalRepsStep = 1;
  static const int intervalRepsMin = 1;
  static const int intervalRepsMax = 20;

  static const int intervalDistanceStepM = 100;
  static const int intervalDistanceMinM = 100;
  static const int intervalDistanceMaxM = 20000;

  static const int restStepSec = 15;
  static const int restMaxSec = 600;

  static const int strengthSetsStep = 1;
  static const int strengthSetsMin = 1;
  static const int strengthSetsMax = 10;

  static const int hiitRoundsStep = 1;
  static const int hiitRoundsMin = 1;
  static const int hiitRoundsMax = 30;

  static const int hiitWorkStepSec = 5;
  static const int hiitWorkMinSec = 5;
  static const int hiitWorkMaxSec = 300;

  static const int hiitRestStepSec = 5;
  static const int hiitRestMaxSec = 300;

  static const int everyMinuteStepSec = 15;
  static const int everyMinuteMinSec = 30;
  static const int everyMinuteMaxSec = 300;

  static const int gameStepMin = 5;
  static const int gamePeriodFloorMin = 5;
  static const int gamePeriodMax = 120;
  static const int gameBreakMax = 30;

  static const int zoneMin = 1;
  static const int zoneMax = 5;

  /// The sport this screen starts.
  final Sport sport;

  final ActivitiesService _activities;
  final WorkoutPlansService _plans;
  final WorkoutSetupStorage _setupStorage;
  final NotesService _notes;
  final LiveHrService _liveHr;
  final BandSessionService _band;
  final ConnectivityState _connectivity;
  final HrZonesService _hrZones;
  final DateTime Function() _now;
  final Future<bool> Function() _locationAllowed;
  final Future<bool> Function() _requestLocationPermission;

  late final Rx<WorkoutSetup> setup;
  late final Rx<LiveHrState> live;
  late final String dayKey;

  final status = LoadStatus.loading.obs;

  /// The saved plans card's own load state.
  final plansStatus = LoadStatus.loading.obs;

  /// The LAST TIME card's own load state.
  final lastTimeStatus = LoadStatus.loading.obs;

  final plans = <IntervalPlan>[].obs;
  final lastWorkout = Rxn<ActivityMetric>();
  final dayNotes = Rxn<DayNotes>();
  final batteryPercent = RxnInt();
  final batteryCharging = false.obs;
  final locationGranted = true.obs;
  final _lastRounds = RxnInt();

  final saveStage = ReadySaveStage.closed.obs;
  final planName = ''.obs;
  final _planLimitHit = false.obs;

  Worker? _liveWorker;
  Worker? _batteryWorker;
  String _fromKey = '';
  String _toKey = '';
  double? _meanPaceSecPerKm;

  @override
  void onInit() {
    super.onInit();
    live.value = _liveHr.state.value;
    _liveWorker = ever(_liveHr.state, (value) => live.value = value);
    _batteryWorker = ever(_band.batteryStatus, _applyBatteryStatus);
    _applyBatteryStatus(_band.batteryStatus.value);
    // The page builds this controller lazily, inside a build. Strap state
    // writes from here would mark other widgets dirty mid-build and throw, so
    // the first start waits for the build to finish.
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
    _batteryWorker?.dispose();
    unawaited(_liveHr.stopMonitoring());
    super.onClose();
  }

  /// Starts or restarts the live heart-rate run.
  Future<void> startLive() async {
    try {
      await _liveHr.startMonitoring();
    } catch (error) {
      AppLogger.instance.log(
        'Ready live heart rate failed',
        tag: 'workouts',
        error: error,
      );
    }
  }

  /// Reads the saved setup and, in parallel, the plans, the sport's last 30
  /// days, today's notes, the strap battery and the location permission.
  Future<void> load() async {
    status.value = LoadStatus.loading;
    final stored = await _readSetup();
    setup.value = stored ?? WorkoutSetup.defaultsFor(sport);
    _fromKey = shiftDayKey(dayKey, -29);
    _toKey = dayKey;
    await Future.wait<void>([
      _loadActivities(_fromKey, _toKey),
      _loadPlans(),
      _loadNotes(dayKey),
      _loadBattery(),
      _loadLocationPermission(),
      _hrZones.resolve(),
    ]);
    status.value = LoadStatus.ready;
  }

  /// Retries only the plans card, for the error strip's Retry action.
  Future<void> retryPlans() => _loadPlans();

  /// Requests the location permission the Outdoor toggle needs.
  Future<void> requestLocation() async {
    try {
      locationGranted.value = await _requestLocationPermission();
    } catch (error) {
      AppLogger.instance.log(
        'Ready location request failed',
        tag: 'workouts',
        error: error,
      );
      locationGranted.value = false;
    }
  }

  /// The page state OpenPencil names, in the documented priority order.
  ReadyPageState get state {
    switch (saveStage.value) {
      case ReadySaveStage.failed:
        return ReadyPageState.saveFailed;
      case ReadySaveStage.saving:
        return ReadyPageState.savingIntervals;
      case ReadySaveStage.naming:
        return planLimitReached
            ? ReadyPageState.planLimit
            : ReadyPageState.saveIntervalsSheet;
      case ReadySaveStage.saved:
        return ReadyPageState.intervalsSaved;
      case ReadySaveStage.closed:
        break;
    }
    if (plansStatus.value == LoadStatus.loading &&
        lastTimeStatus.value == LoadStatus.loading) {
      return ReadyPageState.loadingSavedPlans;
    }
    if (_stopError(plansStatus.value) && _stopError(lastTimeStatus.value)) {
      return ReadyPageState.error;
    }
    if (_connectivity.offline.value) return ReadyPageState.offline;
    if (locationOff) return ReadyPageState.locationOff;
    if (!strapConnected) return ReadyPageState.strapNotConnected;
    if (batteryLow) return ReadyPageState.strapBatteryLow;
    return frameState;
  }

  /// The sport family's frame, ignoring load errors and device problems.
  ReadyPageState get frameState {
    final current = setup.value;
    switch (sport.family) {
      case SportFamily.mindBody:
        return current.mindMode == MindBodyMode.time
            ? ReadyPageState.mindAndBody
            : ReadyPageState.lastTimeFigures;
      case SportFamily.games:
        return current.gameMode == GameMode.periods
            ? ReadyPageState.gamePeriods
            : ReadyPageState.lastTimeFigures;
      case SportFamily.strengthIntervals:
        if (sport.id == 'hiit') {
          return switch (current.hiitMode) {
            HiitMode.everyMinute => ReadyPageState.hiitEveryMinute,
            HiitMode.timed => ReadyPageState.hiitTimed,
            HiitMode.free => ReadyPageState.lastTimeFigures,
          };
        }
        return current.strengthMode == StrengthMode.plan
            ? ReadyPageState.strengthPlan
            : ReadyPageState.lastTimeFigures;
      case SportFamily.distance:
        return switch (current.goal) {
          DistanceGoal.none => ReadyPageState.lastTimeFigures,
          DistanceGoal.distance =>
            current.outdoor
                ? ReadyPageState.distanceGoal
                : ReadyPageState.indoorOutdoorOff,
          DistanceGoal.time => ReadyPageState.timeGoal,
          DistanceGoal.zone => ReadyPageState.heartRateZoneGoal,
          DistanceGoal.intervals => ReadyPageState.runIntervals,
        };
      case SportFamily.indoorCardio:
        return switch (current.goal) {
          DistanceGoal.time => ReadyPageState.timeGoal,
          DistanceGoal.zone => ReadyPageState.heartRateZoneGoal,
          DistanceGoal.none => ReadyPageState.lastTimeFigures,
          DistanceGoal.distance ||
          DistanceGoal.intervals => ReadyPageState.distanceGoal,
        };
      case SportFamily.other:
        return current.goal == DistanceGoal.time
            ? ReadyPageState.timeGoal
            : ReadyPageState.lastTimeFigures;
    }
  }

  static bool _stopError(LoadStatus value) => value == LoadStatus.failed;

  /// The goal modes the sport's family offers, as OpenPencil draws the tabs.
  List<DistanceGoal> get distanceGoals {
    switch (sport.family) {
      case SportFamily.distance:
        return [
          DistanceGoal.none,
          DistanceGoal.distance,
          DistanceGoal.time,
          DistanceGoal.zone,
          if (_isRunning) DistanceGoal.intervals,
        ];
      case SportFamily.indoorCardio:
        return const [DistanceGoal.none, DistanceGoal.time, DistanceGoal.zone];
      default:
        return const [];
    }
  }

  List<StrengthMode> get strengthModes => const [
    StrengthMode.open,
    StrengthMode.plan,
  ];

  List<HiitMode> get hiitModes => const [
    HiitMode.free,
    HiitMode.timed,
    HiitMode.everyMinute,
  ];

  List<HiitPreset> get hiitPresets => const [
    HiitPreset.tabata,
    HiitPreset.fortyTwenty,
    HiitPreset.custom,
  ];

  List<GameMode> get gameModes => const [GameMode.free, GameMode.periods];

  List<PeriodSplit> get gameSplits => const [
    PeriodSplit.halves,
    PeriodSplit.quarters,
    PeriodSplit.periods,
  ];

  List<MindBodyMode> get mindModes => const [
    MindBodyMode.open,
    MindBodyMode.time,
  ];

  bool get _isRunning => sport.id == 'run' || sport.id == 'trail_run';

  bool get isDistanceFamily => sport.family == SportFamily.distance;

  bool get isHiit =>
      sport.family == SportFamily.strengthIntervals && sport.id == 'hiit';

  /// True when the sport records a route and Outdoor is on.
  bool get usesLocation => sport.gps && setup.value.outdoor;

  /// True when an outdoor session has no location permission.
  bool get locationOff => usesLocation && !locationGranted.value;

  /// True while live heart rate holds the strap link.
  bool get strapConnected => live.value.isMonitoring;

  /// True when the connected strap is at 20 % or lower and not charging.
  bool get batteryLow {
    final percent = batteryPercent.value;
    return percent != null &&
        percent <= batteryLowPercent &&
        !batteryCharging.value;
  }

  /// The strap's bpm while the newest sample is fresh.
  int? get bpm => live.value.isLive ? live.value.bpm : null;

  DateTime? get lastStartedAt => lastWorkout.value?.startedAt;

  int? get lastDurationSec => lastWorkout.value?.durationSec;

  double? get lastDistanceM => lastWorkout.value?.distanceM;

  int? get lastAverageBpm => lastWorkout.value?.avgHr;

  int? get lastPeakBpm => lastWorkout.value?.maxHr;

  int? get lastLowBpm => lastWorkout.value?.minHr;

  int? get lastCalories => lastWorkout.value?.calories;

  int? get lastSets => lastWorkout.value?.sets;

  /// Rounds from the last workout's detail, when it recorded any.
  int? get lastRounds => _lastRounds.value;

  /// The newest workout's pace in seconds per kilometre, when it has both a
  /// distance and a duration.
  int? get lastPaceSecPerKm {
    final row = lastWorkout.value;
    return _paceOf(row);
  }

  /// The mean seconds per kilometre of the last up to five same-sport
  /// workouts of the 30 days that have a distance.
  double? get meanPaceSecPerKm => _meanPaceSecPerKm;

  /// The figures the LAST TIME card shows for the current state.
  List<LastTimeFigure> get lastTimeFigures {
    final current = switch (state) {
      ReadyPageState.strapNotConnected ||
      ReadyPageState.offline ||
      ReadyPageState.locationOff ||
      ReadyPageState.strapBatteryLow => frameState,
      _ => state,
    };
    return switch (current) {
      ReadyPageState.distanceGoal ||
      ReadyPageState.heartRateZoneGoal ||
      ReadyPageState.indoorOutdoorOff => const [
        LastTimeFigure.time,
        LastTimeFigure.distance,
        LastTimeFigure.averageBpm,
      ],
      ReadyPageState.timeGoal => const [
        LastTimeFigure.time,
        LastTimeFigure.averageBpm,
        LastTimeFigure.calories,
      ],
      ReadyPageState.strengthPlan => const [
        LastTimeFigure.sets,
        LastTimeFigure.time,
        LastTimeFigure.averageBpm,
      ],
      ReadyPageState.hiitTimed || ReadyPageState.hiitEveryMinute => const [
        LastTimeFigure.rounds,
        LastTimeFigure.peakBpm,
        LastTimeFigure.calories,
      ],
      ReadyPageState.mindAndBody => const [
        LastTimeFigure.time,
        LastTimeFigure.averageBpm,
        LastTimeFigure.lowBpm,
      ],
      ReadyPageState.lastTimeFigures => const [
        LastTimeFigure.time,
        LastTimeFigure.distance,
        LastTimeFigure.pace,
        LastTimeFigure.averageBpm,
        LastTimeFigure.peakBpm,
        LastTimeFigure.calories,
      ],
      ReadyPageState.strapNotConnected ||
      ReadyPageState.offline ||
      ReadyPageState.locationOff ||
      ReadyPageState.strapBatteryLow ||
      ReadyPageState.runIntervals ||
      ReadyPageState.gamePeriods ||
      ReadyPageState.loadingSavedPlans ||
      ReadyPageState.error ||
      ReadyPageState.saveIntervalsSheet ||
      ReadyPageState.savingIntervals ||
      ReadyPageState.intervalsSaved ||
      ReadyPageState.saveFailed ||
      ReadyPageState.planLimit => const [],
    };
  }

  /// The handwritten note slot for the current state, when OpenPencil draws one.
  String? get noteSlot => state == ReadyPageState.strapBatteryLow
      ? _noteSlotFor(frameState)
      : _noteSlotFor(state);

  /// Today's handwritten note for the current state.
  String? get note {
    final slot = noteSlot;
    return slot == null ? null : dayNotes.value?.text(slot);
  }

  static String? _noteSlotFor(ReadyPageState state) {
    return switch (state) {
      ReadyPageState.distanceGoal => 'workouts.ready.00-distance-goal',
      ReadyPageState.timeGoal => 'workouts.ready.01-time-goal',
      ReadyPageState.gamePeriods => 'workouts.ready.06-game-periods',
      ReadyPageState.indoorOutdoorOff => 'workouts.ready.07-indoor-outdoor-off',
      ReadyPageState.lastTimeFigures => 'workouts.ready.08-last-time-figures',
      ReadyPageState.mindAndBody => 'workouts.ready.18-mind-and-body',
      _ => null,
    };
  }

  int? get distanceM => setup.value.distanceM;

  double get distanceKm => (setup.value.distanceM ?? 0) / 1000;

  int? get timeSec => setup.value.timeSec;

  int get timeMinutes => (setup.value.timeSec ?? 0) ~/ 60;

  int get zoneLow => setup.value.zoneLow ?? 2;

  int get zoneHigh => setup.value.zoneHigh ?? 3;

  /// The bpm range of [zone], 1 to 5, from the shared maximum; null while
  /// the maximum is unresolved. The top zone is open ended: its [high] is
  /// its [low].
  ({int low, int high})? zoneRange(int zone) {
    final model = _hrZones.current.value?.model;
    if (model == null) return null;
    final index = zone.clamp(zoneMin, zoneMax);
    final low = model.startBpm(index);
    return (low: low, high: model.endBpm(index) ?? low);
  }

  int get intervalReps => setup.value.intervalReps ?? 6;

  int? get intervalRepDistanceM => setup.value.intervalRepDistanceM;

  int? get intervalRepSec => setup.value.intervalRepSec;

  int get intervalRestSec => setup.value.intervalRestSec ?? 90;

  int get strengthSets => setup.value.strengthSets ?? 4;

  int get strengthRestSec => setup.value.strengthRestSec ?? 90;

  int get hiitRounds => setup.value.hiitRounds ?? 8;

  int get hiitWorkSec => setup.value.hiitWorkSec ?? 20;

  int get hiitRestSec => setup.value.hiitRestSec ?? 10;

  int get hiitRoundEverySec => setup.value.hiitWorkSec ?? 60;

  int get gamePeriodMin => setup.value.periodMin ?? 45;

  int get gameBreakMin => setup.value.breakMin ?? 15;

  int get mindTimeSec => setup.value.mindTimeSec ?? 1200;

  int get mindMinutes => mindTimeSec ~/ 60;

  /// How many game periods the split makes.
  int get periodCount => switch (setup.value.gameSplit) {
    PeriodSplit.halves => 2,
    PeriodSplit.quarters => 4,
    PeriodSplit.periods => 3,
    null => 2,
  };

  /// The goal distance at the mean recent pace, rounded to whole minutes.
  int? get estimatedMinutes {
    final meters = setup.value.distanceM;
    final pace = _meanPaceSecPerKm;
    if (meters == null || pace == null) return null;
    return (meters / 1000 * pace / 60).round();
  }

  /// How long the current setup plans to run, when its numbers say.
  int? get plannedDurationSec {
    final current = setup.value;
    switch (sport.family) {
      case SportFamily.distance:
        return switch (current.goal) {
          DistanceGoal.none || DistanceGoal.zone => null,
          DistanceGoal.distance => _distanceDurationSec(current),
          DistanceGoal.time => current.timeSec,
          DistanceGoal.intervals => _intervalDurationSec(current),
        };
      case SportFamily.indoorCardio:
        return current.goal == DistanceGoal.time ? current.timeSec : null;
      case SportFamily.strengthIntervals:
        if (sport.id == 'hiit') {
          return switch (current.hiitMode) {
            HiitMode.free => null,
            HiitMode.timed =>
              (current.hiitRounds ?? 8) *
                  ((current.hiitWorkSec ?? 20) + (current.hiitRestSec ?? 10)),
            HiitMode.everyMinute =>
              (current.hiitRounds ?? 10) * (current.hiitWorkSec ?? 60),
          };
        }
        return current.strengthMode == StrengthMode.plan
            ? (current.strengthSets ?? 4) *
                  (60 + (current.strengthRestSec ?? 90))
            : null;
      case SportFamily.mindBody:
        return current.mindMode == MindBodyMode.time
            ? current.mindTimeSec
            : null;
      case SportFamily.games:
        if (current.gameMode != GameMode.periods) return null;
        final periods = switch (current.gameSplit) {
          PeriodSplit.halves || null => 2,
          PeriodSplit.quarters => 4,
          PeriodSplit.periods => 3,
        };
        final play = periods * (current.periodMin ?? 45) * 60;
        final breaks = (periods - 1) * (current.breakMin ?? 15) * 60;
        return play + breaks;
      case SportFamily.other:
        return current.goal == DistanceGoal.time ? current.timeSec : null;
    }
  }

  /// The clock time the current setup ends at, when its duration is known.
  DateTime? get endsAt {
    final seconds = plannedDurationSec;
    if (seconds == null) return null;
    return _now().toUtc().add(Duration(seconds: seconds));
  }

  /// The saved plans the sport can use.
  List<IntervalPlan> get plansForSport => [
    for (final plan in plans)
      if (plan.sportId == sport.id) plan,
  ];

  int get savedPlanCount => plans.length;

  bool get canSavePlan => plans.length < planLimit;

  /// True when saving would make an 11th plan, locally or because the server
  /// answered `workout_plan_limit`.
  bool get planLimitReached => plans.length >= planLimit || _planLimitHit.value;

  /// The saved plan whose numbers match the interval setup, when one does.
  String? get selectedPlanId {
    final current = setup.value;
    for (final plan in plansForSport) {
      if (plan.reps != current.intervalReps) continue;
      if (plan.restSec != current.intervalRestSec) continue;
      if (plan.repDistanceM != current.intervalRepDistanceM) continue;
      if (plan.repSec != current.intervalRepSec) continue;
      return plan.id;
    }
    return null;
  }

  bool get sheetOpen => switch (saveStage.value) {
    ReadySaveStage.naming ||
    ReadySaveStage.saving ||
    ReadySaveStage.failed => true,
    ReadySaveStage.closed || ReadySaveStage.saved => false,
  };

  void setDistanceGoal(DistanceGoal goal) {
    if (sport.family == SportFamily.distance ||
        sport.family == SportFamily.indoorCardio) {
      if (!distanceGoals.contains(goal)) return;
    }
    _closeSaveSheet();
    setup.value = setup.value.copyWith(goal: goal);
  }

  void setStrengthMode(StrengthMode mode) {
    _closeSaveSheet();
    setup.value = setup.value.copyWith(strengthMode: mode);
  }

  void setHiitMode(HiitMode mode) {
    _closeSaveSheet();
    setup.value = setup.value.copyWith(hiitMode: mode);
  }

  void setHiitPreset(HiitPreset preset) {
    _closeSaveSheet();
    final work = switch (preset) {
      HiitPreset.tabata => 20,
      HiitPreset.fortyTwenty => 40,
      HiitPreset.custom => hiitWorkSec,
    };
    final rest = switch (preset) {
      HiitPreset.tabata => 10,
      HiitPreset.fortyTwenty => 20,
      HiitPreset.custom => hiitRestSec,
    };
    setup.value = setup.value.copyWith(
      hiitPreset: preset,
      hiitWorkSec: work,
      hiitRestSec: rest,
    );
  }

  void setGameMode(GameMode mode) {
    _closeSaveSheet();
    setup.value = setup.value.copyWith(gameMode: mode);
  }

  void setGameSplit(PeriodSplit split) {
    _closeSaveSheet();
    setup.value = setup.value.copyWith(gameSplit: split);
  }

  void setMindMode(MindBodyMode mode) {
    _closeSaveSheet();
    setup.value = setup.value.copyWith(mindMode: mode);
  }

  void stepDistance(int ticks) {
    final current = setup.value.distanceM ?? 5000;
    setup.value = setup.value.copyWith(
      distanceM: _bounded(
        current + ticks * distanceStepM,
        distanceMinM,
        distanceMaxM,
      ),
    );
  }

  void stepTimeMinutes(int minutes) {
    final current = setup.value.timeSec ?? 1800;
    setup.value = setup.value.copyWith(
      timeSec: _bounded(
        current + minutes * timeStepSec,
        timeMinSec,
        timeMaxSec,
      ),
    );
  }

  void stepMindMinutes(int minutes) {
    final current = setup.value.mindTimeSec ?? 1200;
    setup.value = setup.value.copyWith(
      mindTimeSec: _bounded(
        current + minutes * mindStepSec,
        mindMinSec,
        mindMaxSec,
      ),
    );
  }

  void stepZoneLow(int delta) {
    final high = zoneHigh;
    setup.value = setup.value.copyWith(
      zoneLow: _bounded(zoneLow + delta, zoneMin, high),
    );
  }

  void stepZoneHigh(int delta) {
    final low = zoneLow;
    setup.value = setup.value.copyWith(
      zoneHigh: _bounded(zoneHigh + delta, low, zoneMax),
    );
  }

  void stepIntervalReps(int delta) {
    setup.value = setup.value.copyWith(
      intervalReps: _bounded(
        intervalReps + delta * intervalRepsStep,
        intervalRepsMin,
        intervalRepsMax,
      ),
    );
  }

  void stepIntervalRepDistance(int steps) {
    final current = setup.value.intervalRepDistanceM ?? 400;
    setup.value = setup.value.copyWith(
      intervalRepDistanceM: _bounded(
        current + steps * intervalDistanceStepM,
        intervalDistanceMinM,
        intervalDistanceMaxM,
      ),
      intervalRepSec: null,
    );
  }

  void stepIntervalRest(int steps) {
    final current = setup.value.intervalRestSec ?? 90;
    setup.value = setup.value.copyWith(
      intervalRestSec: _bounded(current + steps * restStepSec, 0, restMaxSec),
    );
  }

  void stepStrengthSets(int delta) {
    final current = setup.value.strengthSets ?? 4;
    setup.value = setup.value.copyWith(
      strengthSets: _bounded(
        current + delta * strengthSetsStep,
        strengthSetsMin,
        strengthSetsMax,
      ),
    );
  }

  void stepStrengthRest(int steps) {
    final current = setup.value.strengthRestSec ?? 90;
    setup.value = setup.value.copyWith(
      strengthRestSec: _bounded(current + steps * restStepSec, 0, restMaxSec),
    );
  }

  void stepHiitRounds(int delta) {
    final current = setup.value.hiitRounds ?? 8;
    setup.value = setup.value.copyWith(
      hiitRounds: _bounded(
        current + delta * hiitRoundsStep,
        hiitRoundsMin,
        hiitRoundsMax,
      ),
    );
  }

  void stepHiitWork(int steps) {
    final current = setup.value.hiitWorkSec ?? 20;
    setup.value = setup.value.copyWith(
      hiitPreset: HiitPreset.custom,
      hiitWorkSec: _bounded(
        current + steps * hiitWorkStepSec,
        hiitWorkMinSec,
        hiitWorkMaxSec,
      ),
    );
  }

  void stepHiitRest(int steps) {
    final current = setup.value.hiitRestSec ?? 10;
    setup.value = setup.value.copyWith(
      hiitPreset: HiitPreset.custom,
      hiitRestSec: _bounded(
        current + steps * hiitRestStepSec,
        0,
        hiitRestMaxSec,
      ),
    );
  }

  void stepRoundEvery(int steps) {
    final current = setup.value.hiitWorkSec ?? 60;
    setup.value = setup.value.copyWith(
      hiitWorkSec: _bounded(
        current + steps * everyMinuteStepSec,
        everyMinuteMinSec,
        everyMinuteMaxSec,
      ),
    );
  }

  void stepGamePeriod(int steps) {
    final current = setup.value.periodMin ?? 45;
    setup.value = setup.value.copyWith(
      periodMin: _bounded(
        current + steps * gameStepMin,
        gamePeriodFloorMin,
        gamePeriodMax,
      ),
    );
  }

  void stepGameBreak(int steps) {
    final current = setup.value.breakMin ?? 15;
    setup.value = setup.value.copyWith(
      breakMin: _bounded(current + steps * gameStepMin, 0, gameBreakMax),
    );
  }

  void toggleTrackSets() {
    setup.value = setup.value.copyWith(trackSets: !setup.value.trackSets);
  }

  void toggleLogReps() {
    setup.value = setup.value.copyWith(logReps: !setup.value.logReps);
  }

  void toggleEndRestEarly() {
    setup.value = setup.value.copyWith(endRestEarly: !setup.value.endRestEarly);
  }

  void toggleWarmUp() {
    setup.value = setup.value.copyWith(warmUp: !setup.value.warmUp);
  }

  void toggleQuietStrap() {
    setup.value = setup.value.copyWith(quietStrap: !setup.value.quietStrap);
  }

  void toggleAskToEnd() {
    setup.value = setup.value.copyWith(askToEnd: !setup.value.askToEnd);
  }

  /// Turns Outdoor on or off and rechecks the permission when it goes on.
  Future<void> toggleOutdoor() async {
    setup.value = setup.value.copyWith(outdoor: !setup.value.outdoor);
    await _loadLocationPermission();
  }

  /// Opens the save sheet with [name] as the field's starting text.
  void openSavePlan({String name = ''}) {
    if (setup.value.goal != DistanceGoal.intervals) return;
    if (name.isNotEmpty) planName.value = name;
    _planLimitHit.value = false;
    saveStage.value = ReadySaveStage.naming;
  }

  void setPlanName(String value) => planName.value = value;

  /// Closes the sheet unless a save is already running.
  void closeSaveSheet() {
    if (saveStage.value == ReadySaveStage.saving) return;
    _planLimitHit.value = false;
    saveStage.value = ReadySaveStage.closed;
  }

  void dismissSavedToast() {
    if (saveStage.value == ReadySaveStage.saved) {
      saveStage.value = ReadySaveStage.closed;
    }
  }

  /// Saves the interval setup under the typed name.
  Future<void> savePlan() async {
    if (saveStage.value == ReadySaveStage.saving) return;
    final name = planName.value.trim();
    final current = setup.value;
    final distance = current.intervalRepDistanceM;
    final repSec = distance == null ? current.intervalRepSec : null;
    if (planLimitReached || name.isEmpty) return;
    if (distance == null && repSec == null) return;
    final plan = IntervalPlan(
      id: '',
      name: name,
      reps: current.intervalReps ?? 6,
      repDistanceM: distance,
      repSec: repSec,
      restSec: current.intervalRestSec ?? 90,
      sportId: sport.id,
    );
    saveStage.value = ReadySaveStage.saving;
    try {
      final stored = await _plans.save(plan);
      plans.add(stored);
      saveStage.value = ReadySaveStage.saved;
    } catch (error) {
      if (error is ApiException &&
          error.statusCode == 422 &&
          error.code == 'workout_plan_limit') {
        _planLimitHit.value = true;
        saveStage.value = ReadySaveStage.naming;
        return;
      }
      AppLogger.instance.log(
        'Ready plan save failed',
        tag: 'workouts',
        error: error,
      );
      saveStage.value = ReadySaveStage.failed;
    }
  }

  Future<void> retrySave() async {
    if (saveStage.value != ReadySaveStage.failed) return;
    await savePlan();
  }

  /// Applies a saved distance or time plan to the interval setup.
  bool applyPlan(IntervalPlan plan) {
    if (plan.sportId != sport.id) return false;
    if (plan.repDistanceM == null && plan.repSec == null) return false;
    _closeSaveSheet();
    setup.value = setup.value.copyWith(
      goal: DistanceGoal.intervals,
      intervalReps: plan.reps,
      intervalRepDistanceM: plan.repDistanceM,
      intervalRepSec: plan.repSec,
      intervalRestSec: plan.restSec,
    );
    return true;
  }

  /// Saves the setup for this sport and starts the workout.
  Future<void> start() async {
    try {
      await _setupStorage.save(sport.id, setup.value);
    } catch (error) {
      AppLogger.instance.log(
        'Ready setup save failed',
        tag: 'workouts',
        error: error,
      );
    }
  }

  /// Opens the HR zones screen and re-reads the shared provider on return, so
  /// a saved maximum shows here at once.
  Future<void> editZones() async {
    await Get.toNamed<void>(Routes.hrZones);
    try {
      await _hrZones.resolve();
    } catch (error) {
      AppLogger.instance.log(
        'Ready heart zones refresh failed',
        tag: 'workouts',
        error: error,
      );
    }
  }

  /// Saves the setup and opens the live screen for this sport. A distance
  /// sport opens the distance live screen; every other family opens the
  /// modes live screen.
  Future<void> beginWorkout() async {
    await start();
    Get.toNamed<void>(
      Routes.liveFor(sport.family),
      parameters: {Routes.sportParam: sport.id},
    );
  }

  Future<WorkoutSetup?> _readSetup() async {
    try {
      return await _setupStorage.read(sport.id);
    } catch (error) {
      AppLogger.instance.log(
        'Ready setup read failed',
        tag: 'workouts',
        error: error,
      );
      return null;
    }
  }

  Future<void> _loadActivities(String from, String to) async {
    lastTimeStatus.value = LoadStatus.loading;
    _lastRounds.value = null;
    try {
      final rows = await _activities.fetchRange(from, to);
      _applyActivities(rows, from: from, to: to);
      lastTimeStatus.value = LoadStatus.ready;
      await _loadLastRounds();
    } catch (_) {
      lastTimeStatus.value = LoadStatus.failed;
    }
  }

  Future<void> _loadLastRounds() async {
    if (!isHiit) return;
    final id = lastWorkout.value?.id;
    if (id == null) return;
    try {
      final detail = await _activities.fetchDetail(id);
      _lastRounds.value = detail.rounds?.length;
    } catch (error) {
      AppLogger.instance.log(
        'Ready workout detail failed',
        tag: 'workouts',
        error: error,
      );
    }
  }

  void _applyActivities(
    List<ActivityMetric> rows, {
    required String from,
    required String to,
  }) {
    final same = <ActivityMetric>[];
    for (final row in rows) {
      if (row.kind != ActivityKind.workout) continue;
      if (row.sport?.id != sport.id) continue;
      if (row.dayKey.compareTo(from) < 0) continue;
      if (row.dayKey.compareTo(to) > 0) continue;
      same.add(row);
    }
    same.sort((a, b) => b.startedAt.compareTo(a.startedAt));
    lastWorkout.value = same.isEmpty ? null : same.first;
    final paces = <double>[];
    for (final row in same) {
      if (paces.length == 5) break;
      final pace = _rawPaceOf(row);
      if (pace == null) continue;
      paces.add(pace);
    }
    if (paces.isEmpty) {
      _meanPaceSecPerKm = null;
    } else {
      _meanPaceSecPerKm =
          paces.fold<double>(0, (total, pace) => total + pace) / paces.length;
    }
  }

  static int? _paceOf(ActivityMetric? row) {
    final pace = _rawPaceOf(row);
    return pace?.round();
  }

  static double? _rawPaceOf(ActivityMetric? row) {
    final distance = row?.distanceM;
    final duration = row?.durationSec;
    if (row == null || distance == null || distance <= 0) return null;
    if (duration == null || duration <= 0) return null;
    return duration / (distance / 1000);
  }

  int? _distanceDurationSec(WorkoutSetup current) {
    final meters = current.distanceM;
    final pace = _meanPaceSecPerKm;
    if (meters == null || pace == null) return null;
    return (meters / 1000 * pace).round();
  }

  int? _intervalDurationSec(WorkoutSetup current) {
    final reps = current.intervalReps;
    if (reps == null) return null;
    final rest = (current.intervalRestSec ?? 90).toDouble();
    final timedRep = current.intervalRepSec;
    if (timedRep != null) return (reps * (timedRep + rest)).round();
    final meters = current.intervalRepDistanceM;
    final pace = _meanPaceSecPerKm;
    if (meters == null || pace == null) return null;
    final repSec = meters / 1000 * pace;
    return (reps * (repSec + rest)).round();
  }

  Future<void> _loadPlans() async {
    plansStatus.value = LoadStatus.loading;
    try {
      final rows = await _plans.fetch();
      plans.assignAll(rows);
      plansStatus.value = LoadStatus.ready;
    } catch (_) {
      plansStatus.value = LoadStatus.failed;
    }
  }

  Future<void> _loadNotes(String day) async {
    try {
      dayNotes.value = await _notes.fetchDay(day);
    } catch (error) {
      AppLogger.instance.log(
        'Ready notes failed',
        tag: 'workouts',
        error: error,
      );
    }
  }

  Future<void> _loadBattery() async {
    try {
      batteryPercent.value = await _band.savedBattery();
    } catch (_) {
      batteryPercent.value = null;
    }
    _applyBatteryStatus(_band.batteryStatus.value);
  }

  void _applyBatteryStatus(StrapBatteryStatus? status) {
    if (status == null) return;
    batteryPercent.value = status.level;
    batteryCharging.value = status.isCharging;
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
        'Ready location check failed',
        tag: 'workouts',
        error: error,
      );
      locationGranted.value = false;
    }
  }

  void _closeSaveSheet() {
    if (saveStage.value == ReadySaveStage.saving) return;
    _planLimitHit.value = false;
    if (saveStage.value != ReadySaveStage.closed) {
      saveStage.value = ReadySaveStage.closed;
    }
  }

  static int _bounded(int value, int min, int max) =>
      value.clamp(min, max).toInt();

  static const WorkoutLocationPermission _locationPermission =
      PlatformWorkoutLocationPermission();

  static Future<bool> _defaultLocationAllowed() =>
      _locationPermission.isAllowed();

  static Future<bool> _defaultRequestLocationPermission() =>
      _locationPermission.request();
}
