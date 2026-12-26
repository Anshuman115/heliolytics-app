import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/haptics/app_haptics.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/models/strap_battery_status.dart';
import 'package:heliolytics/data/models/workout_setup.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/data/services/workouts/workout_location_permission.dart';
import 'package:heliolytics/data/services/workouts/strap_release.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/data/services/workouts/workout_setup_storage.dart';
import 'package:heliolytics/modules/workouts/views/route_location_prompt.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The Ready screen states, highest priority first:
///
/// 1. [loading] while the last workout is still loading.
/// 2. [error] when that load failed.
/// 3. [locationOff] when an outdoor sport has no location permission.
/// 4. [offline] while the screen shows a saved copy.
/// 5. [strapNotConnected] when live heart rate is not running.
/// 6. [strapBatteryLow] when the connected strap reports 20 % or less and is
///    not charging.
/// 7. [free] otherwise.
enum ReadyPageState {
  loading,
  error,
  locationOff,
  offline,
  strapNotConnected,
  strapBatteryLow,
  free,
}

/// One figure the LAST TIME card can show.
enum LastTimeFigure { time, distance, pace, averageBpm, peakBpm, calories }

/// The Workouts Ready screen for one sport: the last time it was done, and
/// the start of the next workout. Every workout is free, so there is no goal
/// or plan to set.
class ReadyController extends GetxController {
  ReadyController({
    required Sport sport,
    required ActivitiesService activities,
    required WorkoutRecorderService recorder,
    required WorkoutSetupStorage setupStorage,
    required LiveHrService liveHr,
    required BandSessionService band,
    required ConnectivityState connectivity,
    required HrZonesService hrZones,
    DateTime Function()? now,
    Future<bool> Function()? locationAllowed,
    Future<bool> Function()? requestLocationPermission,
    Future<void> Function()? askForRoute,
  }) : _sport = Rx<Sport>(sport),
       _activities = activities,
       _recorder = recorder,
       _setupStorage = setupStorage,
       _liveHr = liveHr,
       _band = band,
       _connectivity = connectivity,
       _hrZones = hrZones,
       _locationAllowed = locationAllowed ?? _defaultLocationAllowed,
       _requestLocationPermission =
           requestLocationPermission ?? turnOnRouteLocation,
       _askForRoute = askForRoute ?? askForRouteLocation {
    setup = Rx<WorkoutSetup>(WorkoutSetup.defaultsFor(sport));
    live = Rx<LiveHrState>(_liveHr.state.value);
    dayKey = todayDayKey(now: (now ?? DateTime.now)());
  }

  /// The battery level at or below which the strap warning shows.
  static const int batteryLowPercent = 20;

  static const int buzzDefaultBpm = 160;
  static const int buzzMinBpm = 100;
  static const int buzzMaxBpm = 220;
  static const int buzzStepBpm = 5;

  final Rx<Sport> _sport;

  /// The sport this screen starts.
  Sport get sport => _sport.value;

  final ActivitiesService _activities;
  final WorkoutRecorderService _recorder;
  final WorkoutSetupStorage _setupStorage;
  final LiveHrService _liveHr;
  final BandSessionService _band;
  final ConnectivityState _connectivity;
  final HrZonesService _hrZones;
  final Future<bool> Function() _locationAllowed;
  final Future<bool> Function() _requestLocationPermission;
  final Future<void> Function() _askForRoute;

  late final Rx<WorkoutSetup> setup;
  late final Rx<LiveHrState> live;
  late final String dayKey;

  /// The LAST TIME card's load state.
  final lastTimeStatus = LoadStatus.loading.obs;

  final lastWorkout = Rxn<ActivityMetric>();
  final batteryPercent = RxnInt();
  final batteryCharging = false.obs;
  final locationGranted = true.obs;

  /// True while a Connect the user tapped is running.
  final connecting = false.obs;

  /// True once the sport's saved setup is read, so a choice made on the Buzz
  /// above sheet is not saved over it or replaced by it.
  final setupLoaded = false.obs;

  final buzzSheetOpen = false.obs;

  /// The sheet's switch and limit, saved on Done.
  final buzzOn = false.obs;
  final buzzBpm = buzzDefaultBpm.obs;
  final buzzSaving = false.obs;
  final buzzSaveFailed = false.obs;

  /// The limit the switch was last turned off at.
  int? _lastBuzzBpm;

  Worker? _liveWorker;
  Worker? _strapWorker;
  Worker? _batteryWorker;

  @override
  void onInit() {
    super.onInit();
    live.value = _liveHr.state.value;
    _liveWorker = ever(_liveHr.state, (value) => live.value = value);
    _strapWorker = onStrapReleased(_band, () {
      if (!isClosed) unawaited(startLive());
    });
    _batteryWorker = ever(_band.batteryStatus, _applyBatteryStatus);
    _applyBatteryStatus(_band.batteryStatus.value);
    // The page builds this controller lazily, inside a build. Strap state
    // writes from here would mark other widgets dirty mid-build and throw, so
    // the first start waits for the build to finish.
    unawaited(
      Future<void>.microtask(() {
        if (!isClosed) return connect();
      }),
    );
    unawaited(load());
  }

  @override
  void onClose() {
    _liveWorker?.dispose();
    _strapWorker?.dispose();
    _batteryWorker?.dispose();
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
        'Ready live heart rate failed',
        tag: 'workouts',
        error: error,
      );
    }
  }

  /// Starts live heart rate, busy until it has started or failed. The page
  /// opening and the banner's Connect both use it.
  Future<void> connect() async {
    _liveHr.endOwnerHold();
    if (connecting.value) return;
    connecting.value = true;
    try {
      await startLive();
    } finally {
      connecting.value = false;
    }
  }

  /// Shows [next] instead, with its own setup and last time.
  Future<void> changeSport(Sport next) async {
    if (next.id == sport.id) return;
    _sport.value = next;
    setup.value = WorkoutSetup.defaultsFor(next);
    setupLoaded.value = false;
    _lastBuzzBpm = null;
    lastWorkout.value = null;
    lastTimeStatus.value = LoadStatus.loading;
    await load();
  }

  /// Reads the saved setup and, in parallel, the sport's last 30 days, the
  /// strap battery and the location permission. The heart zones are read here
  /// too, so the workout starts on the newest ones.
  Future<void> load() async {
    final asked = sport;
    final saved = await _readSetup();
    // Another sport was picked meanwhile, and reads its own.
    if (asked.id != sport.id) return;
    setup.value = saved ?? WorkoutSetup.defaultsFor(sport);
    setupLoaded.value = true;
    await Future.wait<void>([
      loadLastTime(),
      _loadBattery(),
      _loadLocationPermission(),
      _loadZones(),
    ]);
  }

  /// Reads the newest workout of this sport in the last 30 days.
  Future<void> loadLastTime() async {
    lastTimeStatus.value = LoadStatus.loading;
    final from = shiftDayKey(dayKey, -29);
    final asked = sport;
    try {
      final rows = await _activities.fetchRange(from, dayKey);
      if (asked.id != sport.id) return;
      ActivityMetric? newest;
      for (final row in rows) {
        if (row.kind != ActivityKind.workout) continue;
        if (row.sport?.id != sport.id) continue;
        if (row.dayKey.compareTo(from) < 0) continue;
        if (row.dayKey.compareTo(dayKey) > 0) continue;
        if (newest == null || row.startedAt.isAfter(newest.startedAt)) {
          newest = row;
        }
      }
      lastWorkout.value = newest;
      lastTimeStatus.value = LoadStatus.ready;
    } catch (_) {
      if (asked.id != sport.id) return;
      lastTimeStatus.value = LoadStatus.failed;
    }
  }

  /// Reads location again, after the user may have changed it in settings.
  Future<void> recheckLocation() => _loadLocationPermission();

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

  /// The page state, in the documented priority order.
  ReadyPageState get state {
    if (lastTimeStatus.value == LoadStatus.loading) {
      return ReadyPageState.loading;
    }
    if (lastTimeStatus.value == LoadStatus.failed) return ReadyPageState.error;
    if (locationOff) return ReadyPageState.locationOff;
    if (_connectivity.offline.value) return ReadyPageState.offline;
    if (!strapConnected) return ReadyPageState.strapNotConnected;
    if (batteryLow) return ReadyPageState.strapBatteryLow;
    return ReadyPageState.free;
  }

  /// True when the sport records a route and Outdoor is on.
  bool get usesLocation => sport.gps && setup.value.outdoor;

  /// True when an outdoor session has no location permission.
  bool get locationOff => usesLocation && !locationGranted.value;

  /// True while live heart rate holds the strap link.
  bool get strapConnected => !connecting.value && live.value.isMonitoring;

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

  int? get lastCalories => lastWorkout.value?.calories;

  /// The newest workout's pace in seconds per kilometre, when it has both a
  /// distance and a duration.
  int? get lastPaceSecPerKm {
    final distance = lastDistanceM;
    final duration = lastDurationSec;
    if (distance == null || distance <= 0) return null;
    if (duration == null || duration <= 0) return null;
    return (duration / (distance / 1000)).round();
  }

  /// The figures the LAST TIME card shows: distance and pace only for a sport
  /// that covers ground.
  List<LastTimeFigure> get lastTimeFigures =>
      sport.family == SportFamily.distance
      ? LastTimeFigure.values
      : const [
          LastTimeFigure.time,
          LastTimeFigure.averageBpm,
          LastTimeFigure.peakBpm,
        ];

  /// Turns Outdoor on or off and rechecks the permission when it goes on.
  Future<void> toggleOutdoor() async {
    setup.value = setup.value.withOutdoor(!setup.value.outdoor);
    await _loadLocationPermission();
  }

  void openBuzzSheet() {
    if (!setupLoaded.value) return;
    final limit = setup.value.buzzAbove;
    buzzOn.value = limit != null;
    buzzBpm.value = limit ?? _lastBuzzBpm ?? buzzDefaultBpm;
    buzzSaveFailed.value = false;
    buzzSheetOpen.value = true;
  }

  /// Closes the sheet without saving; a running save keeps it up.
  void closeBuzzSheet() {
    if (!buzzSaving.value) buzzSheetOpen.value = false;
  }

  void setBuzzOn(bool on) {
    if (!buzzSaving.value) buzzOn.value = on;
  }

  /// Moves the limit by [steps] of [buzzStepBpm], within the allowed range.
  void stepBuzz(int steps) {
    if (buzzSaving.value) return;
    buzzBpm.value = (buzzBpm.value + steps * buzzStepBpm).clamp(
      buzzMinBpm,
      buzzMaxBpm,
    );
  }

  /// Saves the sheet's choice for this sport and closes it. A failed save
  /// keeps the old limit and leaves the sheet up.
  Future<void> saveBuzz() async {
    if (buzzSaving.value) return;
    buzzSaving.value = true;
    buzzSaveFailed.value = false;
    final next = WorkoutSetup(
      outdoor: setup.value.outdoor,
      buzzAbove: buzzOn.value ? buzzBpm.value : null,
    );
    try {
      await _setupStorage.save(sport.id, next);
      _lastBuzzBpm = buzzBpm.value;
      setup.value = next;
      buzzSheetOpen.value = false;
    } catch (error) {
      AppLogger.instance.log(
        'Ready buzz limit save failed',
        tag: 'workouts',
        error: error,
      );
      buzzSaveFailed.value = true;
    } finally {
      buzzSaving.value = false;
    }
  }

  /// The sport of another workout that is still running, which [beginWorkout]
  /// would end; null when there is none.
  Sport? get runningOther {
    final id = _recorder.session?.sportId;
    if (!_recorder.isRunning || id == null || id == sport.id) return null;
    return sportById(id) ?? sportById('free_training');
  }

  /// Opens the live screen of the [running] workout.
  void openRunning(Sport running) => _openLive(running);

  /// Ends and saves the running workout, then starts this one.
  Future<void> endRunningAndBegin() async {
    await _recorder.stop();
    if (!isClosed) await beginWorkout();
  }

  /// Starts recording on the tap, then opens the live screen.
  ///
  /// The setup pages leave the stack, so minimising the live screen shows the
  /// tabs with the workout above the tab bar, not this page's Start again.
  Future<void> beginWorkout() async {
    if (locationOff) {
      try {
        await _askForRoute();
      } catch (error) {
        AppLogger.instance.log(
          'Ready location request failed',
          tag: 'workouts',
          error: error,
        );
      }
      if (isClosed) return;
    }
    unawaited(_startRecording());
    unawaited(_saveSetup());
    _openLive(sport);
  }

  void _openLive(Sport target) => unawaited(
    Get.offNamedUntil<void>(
      Routes.liveFor(target.family),
      (route) => route.isFirst,
      parameters: {Routes.sportParam: target.id},
    ),
  );

  /// Vibrates once for a new workout, not for one that was already running.
  /// The recorder holds the new one before it first waits, so a permission
  /// prompt does not delay it.
  Future<void> _startRecording() async {
    final running = _recorder.isRunning ? _recorder.clientId : null;
    try {
      final started = _recorder.startOrAttach(
        sport.id,
        outdoor: setup.value.outdoor,
      );
      if (_recorder.isRunning && _recorder.clientId != running) {
        AppHaptics.action();
      }
      await started;
    } catch (error) {
      AppLogger.instance.log(
        'Ready workout start failed',
        tag: 'workouts',
        error: error,
      );
    }
  }

  Future<void> _saveSetup() async {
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

  Future<void> _loadZones() async {
    try {
      await _hrZones.resolve();
    } catch (error) {
      AppLogger.instance.log(
        'Ready heart zones read failed',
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
    if (!usesLocation) {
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

  static const PlatformWorkoutLocationPermission _locationPermission =
      PlatformWorkoutLocationPermission();

  static Future<bool> _defaultLocationAllowed() =>
      _locationPermission.isUsable();
}
