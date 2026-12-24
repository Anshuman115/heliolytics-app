import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/hr_zones.dart';
import 'package:heliolytics/core/route/route_geometry.dart';
import 'package:heliolytics/core/utils/activity_origin.dart';
import 'package:heliolytics/core/utils/sport_display.dart';
import 'package:heliolytics/data/models/activity_detail.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/activity_route.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/edit_workout_request.dart';
import 'package:heliolytics/data/models/hr_sample.dart';
import 'package:heliolytics/data/models/recovery_time_summary.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/recovery_time_summary_service.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/data/services/workouts/workout_track_math.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The Workout summary states OpenPencil draws.
enum WorkoutSummaryState {
  loading,
  failed,
  offline,
  loadInfo,
  timeToRecover,
  noHrReadings,
  strength,
  hiitRounds,
  mind,
  run,
  saving,
  notSaved,
}

/// The sets of one exercise, in the order the workout recorded them.
class WorkoutExerciseSets {
  const WorkoutExerciseSets({required this.exercise, required this.sets});

  /// The exercise name, or null when the server sent none.
  final String? exercise;
  final List<ActivitySet> sets;
}

/// Workouts › Workout summary: one workout's recorded detail.
///
/// State priority, strongest first: loading while the first read runs;
/// failed when the read threw and nothing good is loaded; saving while the
/// page shows the phone's copy and its upload runs, and notSaved once that
/// upload failed;
/// offline while the phone is offline and this controller still holds the
/// last good detail of this id; loadInfo while the Load info sheet is open;
/// timeToRecover while the time to recover view is open; noHrReadings when the
/// detail carries no heart rate at all; then the sport kind: strength when
/// sets are present, HIIT rounds when rounds are present, mind for a mind and
/// body sport, and run otherwise.
class WorkoutSummaryController extends GetxController {
  WorkoutSummaryController({
    required this.id,
    this.localClientId,
    WorkoutRecorderService? recorder,
    required ActivitiesService activities,
    required NotesService notes,
    required MetricSeriesService series,
    required RecoveryTimeSummaryService recovery,
    required ConnectivityState connectivity,
    required HrZonesService hrZones,
    DateTime Function()? now,
  }) : _recorder = recorder,
       _serverId = localClientId == null ? id : null,
       _activities = activities,
       _notes = notes,
       _series = series,
       _recovery = recovery,
       _connectivity = connectivity,
       _hrZones = hrZones,
       _now = now ?? DateTime.now;

  /// The server activity id the page was opened for; empty when the page was
  /// opened for the phone's copy under [localClientId].
  final String id;

  /// The client id of the phone's copy when the summary was opened for a
  /// workout the server has not saved yet; null for a served activity.
  final String? localClientId;

  final WorkoutRecorderService? _recorder;
  final ActivitiesService _activities;
  final NotesService _notes;
  final MetricSeriesService _series;
  final RecoveryTimeSummaryService _recovery;
  final ConnectivityState _connectivity;
  final HrZonesService _hrZones;
  final DateTime Function() _now;

  /// The server id the summary reads. Null while the page shows the phone's
  /// copy and the upload has not returned an id yet.
  String? _serverId;

  /// True while [detail] holds the phone's copy of the finished workout.
  bool _localCopy = false;

  final status = LoadStatus.loading.obs;
  final detail = Rxn<ActivityDetail>();
  final dayNotes = Rxn<DayNotes>();
  final recoverySummary = Rxn<RecoveryTimeSummary>();
  final loadInfoOpen = false.obs;

  /// The recorded route's line, or null while there is none to show.
  final route = Rxn<RouteDrawing>();
  final routeFailed = false.obs;
  final timeToRecoverOpen = false.obs;

  /// True while the toast under the page offers Undo for the deleted workout.
  final deletedToast = false.obs;

  /// True while the deleted workout could not be put back; the toast offers
  /// Close and the page does not claim the workout was restored.
  final restoreFailed = false.obs;

  String? _deletedId;
  String? _deletedDayKey;
  bool _deleteUndoUsed = false;
  final RxBool _deleteUndoing = false.obs;
  final RxBool _deleteRouteOpen = false.obs;
  final RxBool _deletedCommitted = false.obs;
  Timer? _deleteToastTimer;

  /// True while the page may open the delete confirm. A committed delete, its
  /// toast, a pending Undo and a failed restore all keep it closed, and so
  /// does a running upload: the server would store the workout after it.
  bool get canDelete =>
      state != WorkoutSummaryState.saving &&
      !_deleteRouteOpen.value &&
      !deletedToast.value &&
      !_deleteUndoing.value &&
      !_deletedCommitted.value &&
      !restoreFailed.value;

  /// True while the deleted toast still offers its one Undo.
  bool get canUndoDelete =>
      deletedToast.value && !_deleteUndoUsed && !_deleteUndoing.value;

  ActivityDetail? _lastGood;
  /// The heart rate inside the workout's span, for the charts.
  final RxList<HeartRateSample> samples = <HeartRateSample>[].obs;
  bool _samplesFailed = false;
  int _generation = 0;
  StreamSubscription<String>? _activityChanges;
  Worker? _landedWorker;

  @override
  void onInit() {
    super.onInit();
    final recorder = _recorder;
    if (recorder != null && localClientId != null) {
      _landedWorker = ever(recorder.landed, (_) {
        if (_localCopy) unawaited(_showServerCopy());
      });
    }
    _activityChanges = _activities.changes.listen((changed) {
      // The upload marks the day changed before the server's id is known.
      if (_localCopy) return;
      final key = detail.value?.dayKey ?? _lastGood?.dayKey;
      if (key == null || changed != key) return;
      // The delete flow owns its own refresh: keep the last good workout
      // under the Undo toast until the toast ends or Undo restores it.
      if (_deleteRouteOpen.value || deletedToast.value) return;
      unawaited(load());
    });
    if (_hrZones.current.value == null) unawaited(_hrZones.resolve());
    unawaited(load());
  }

  @override
  void onClose() {
    unawaited(_activityChanges?.cancel());
    _landedWorker?.dispose();
    _deleteToastTimer?.cancel();
    super.onClose();
  }

  /// Reads the workout detail and, in parallel, the day's hand notes and the
  /// heart rate series of the workout's window. A failed note or series read
  /// leaves those values empty; neither fails the screen. A failed detail read
  /// keeps the last good detail, so Retry and the offline state still have
  /// something to show. While the page holds the phone's copy the read comes
  /// from the recorder or its storage instead of the server.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    detail.value = null;
    dayNotes.value = null;
    recoverySummary.value = null;
    route.value = null;
    routeFailed.value = false;
    samples.clear();
    _samplesFailed = false;

    final serverId = _serverId ??= _landedServerId;
    if (serverId == null) {
      await _loadLocal(generation);
      return;
    }
    _localCopy = false;

    final ActivityDetail loaded;
    try {
      loaded = await _activities.fetchDetail(serverId);
    } catch (_) {
      if (generation != _generation) return;
      status.value = LoadStatus.failed;
      detail.value = _lastGood;
      return;
    }
    if (generation != _generation) return;
    await _showServed(loaded, generation);
  }

  /// The server's id of the phone's copy, once its upload landed.
  String? get _landedServerId {
    final landed = _recorder?.landed.value;
    return landed != null && landed.clientId == localClientId
        ? landed.serverId
        : null;
  }

  /// Replaces the phone's copy with the server's, which stays on the page
  /// until the server's is read.
  Future<void> _showServerCopy() async {
    final serverId = _landedServerId;
    if (serverId == null) return;
    _serverId = serverId;
    final generation = ++_generation;
    final ActivityDetail loaded;
    try {
      loaded = await _activities.fetchDetail(serverId);
    } catch (error) {
      if (generation != _generation) return;
      AppLogger.instance.log(
        'Saved workout did not load',
        tag: 'workouts',
        error: error,
      );
      _localCopy = false;
      status.value = LoadStatus.failed;
      return;
    }
    if (generation != _generation) return;
    _localCopy = false;
    await _showServed(loaded, generation);
  }

  Future<void> _showServed(ActivityDetail loaded, int generation) async {
    _lastGood = loaded;
    detail.value = loaded;
    status.value = LoadStatus.ready;

    final notesLoad = _loadNotes(loaded.dayKey, generation);
    final seriesLoad = _loadSamples(loaded, generation);
    final recoveryLoad = _loadRecovery(loaded.dayKey, generation);
    final routeLoad = sportFamily == SportFamily.distance
        ? _loadRoute(loaded.id ?? _serverId!, generation)
        : Future<void>.value();
    await Future.wait<void>([notesLoad, seriesLoad, recoveryLoad, routeLoad]);
  }

  Future<void> _loadRoute(String serverId, int generation) async {
    try {
      final read = await _activities.fetchRoute(serverId);
      if (generation != _generation) return;
      final points = read?.points ?? const <RoutePoint>[];
      route.value = points.isEmpty ? null : RouteDrawing.from(points);
    } catch (error) {
      AppLogger.instance.log('Route read failed', tag: 'workouts', error: error);
      if (generation == _generation) routeFailed.value = true;
    }
  }

  void openRoute() {
    final serverId = _serverId;
    if (serverId != null) Get.toNamed<void>(Routes.routeMap(serverId));
  }

  /// The page state OpenPencil names, in the documented priority order.
  WorkoutSummaryState get state {
    if (status.value == LoadStatus.loading && detail.value == null) {
      return WorkoutSummaryState.loading;
    }
    final loaded = detail.value;
    if (loaded == null) return WorkoutSummaryState.failed;
    if (_localCopy) {
      final recorder = _recorder;
      final saving =
          recorder != null &&
          recorder.clientId == localClientId &&
          !recorder.notSaved.value;
      return saving ? WorkoutSummaryState.saving : WorkoutSummaryState.notSaved;
    }
    // Asked for by the user, so it shows over a saved or offline copy too.
    if (loadInfoOpen.value) return WorkoutSummaryState.loadInfo;
    if (status.value == LoadStatus.failed) {
      return _connectivity.offline.value
          ? WorkoutSummaryState.offline
          : WorkoutSummaryState.failed;
    }
    if (_connectivity.offline.value && loaded.id == _serverId) {
      return WorkoutSummaryState.offline;
    }
    if (timeToRecoverOpen.value) return WorkoutSummaryState.timeToRecover;
    if (loaded.avgHr == null && loaded.maxHr == null && loaded.zones.isEmpty) {
      return WorkoutSummaryState.noHrReadings;
    }
    if ((loaded.sets ?? const []).isNotEmpty) {
      return WorkoutSummaryState.strength;
    }
    if ((loaded.rounds ?? const []).isNotEmpty) {
      return WorkoutSummaryState.hiitRounds;
    }
    if (_isMind(loaded)) return WorkoutSummaryState.mind;
    return WorkoutSummaryState.run;
  }

  /// Opens Edit workout to trim the recorded workout's times. The phone's
  /// unsaved copy has no server row to edit.
  void openEdit() {
    final loaded = detail.value;
    if (loaded == null || _localCopy) return;
    Get.toNamed<void>(
      Routes.editWorkout,
      arguments: EditWorkoutRequest.trim(
        id: loaded.id ?? id,
        dayKey: loaded.dayKey,
        start: loaded.startedAt,
        end: loaded.endedAt,
        recordedStart: loaded.originalStart,
        recordedEnd: loaded.originalEnd,
        samples: samples.toList(),
      ),
    );
  }

  /// Opens the delete confirm over the workout summary. A served workout
  /// deletes on the server; the phone's copy is discarded and the summary
  /// closes.
  Future<void> openDelete() async {
    final loaded = detail.value;
    if (loaded == null || !canDelete) return;
    final local = _localCopy;
    final clientId = local ? localClientId : null;
    if (local && clientId == null) return;
    _deleteRouteOpen.value = true;
    final result = await Get.toNamed<Object?>(
      Routes.editWorkout,
      arguments: EditWorkoutRequest.delete(
        id: local ? null : (loaded.id ?? id),
        localClientId: clientId,
        dayKey: loaded.dayKey,
      ),
    );
    _deleteRouteOpen.value = false;
    if (result is EditWorkoutDeleted) {
      _showDeletedToast(result);
      return;
    }
    if (!local || clientId == null) return;
    final recorder = _recorder;
    if (recorder == null || recorder.localRecording(clientId) != null) return;
    _leaveIfCurrent(Routes.workoutSummaryLocal(clientId));
  }

  void _showDeletedToast(EditWorkoutDeleted deleted) {
    _deleteToastTimer?.cancel();
    _deletedId = deleted.id;
    _deletedDayKey = deleted.dayKey;
    _deleteUndoUsed = false;
    _deletedCommitted.value = true;
    restoreFailed.value = false;
    deletedToast.value = true;
    _deleteToastTimer = Timer(const Duration(seconds: 5), () {
      deletedToast.value = false;
      _deleteUndoUsed = true;
      // The workout is gone once the toast ends: leave its page if it is
      // still the current route, never whatever route is on top now.
      _leaveIfCurrent(_summaryRoute);
    });
  }

  /// Puts the deleted workout back once, cancels the exit timer first, and
  /// refreshes the page. A failed restore never claims success.
  Future<bool> undoDelete() async {
    if (!canUndoDelete) return false;
    final deletedId = _deletedId;
    final deletedDay = _deletedDayKey;
    if (deletedId == null || deletedDay == null) return false;
    _deleteToastTimer?.cancel();
    _deleteToastTimer = null;
    _deleteUndoUsed = true;
    _deleteUndoing.value = true;
    try {
      await _activities.restoreActivity(deletedId);
      _deletedCommitted.value = false;
      _activities.markChanged(deletedDay);
      // Keep the deleted toast while the refresh runs so its listener stays
      // suppressed; there is exactly one load.
      await load();
      deletedToast.value = false;
      restoreFailed.value = false;
      _deletedId = null;
      _deletedDayKey = null;
      return true;
    } catch (error) {
      AppLogger.instance.log(
        'Workout delete undo failed',
        tag: 'workouts',
        error: error,
      );
      deletedToast.value = false;
      restoreFailed.value = true;
      _deletedId = null;
      _deletedDayKey = null;
      return false;
    } finally {
      _deleteUndoing.value = false;
    }
  }

  /// Closes the restore failure toast, then leaves this summary; the workout
  /// stays deleted.
  void closeRestoreFailure() {
    restoreFailed.value = false;
    _leaveIfCurrent(_summaryRoute);
  }

  /// The route this page was opened under, used to leave only this page. It
  /// stays the same when a phone copy uploads and the page starts reading the
  /// server's copy.
  String get _summaryRoute => localClientId != null
      ? Routes.workoutSummaryLocal(localClientId!)
      : Routes.workoutSummary(id);

  void _leaveIfCurrent(String route) {
    if (Get.currentRoute != route) return;
    final navigator = Get.key.currentState;
    if (navigator != null && navigator.canPop()) navigator.pop();
  }

  /// Sends the phone's copy again. The page moves to the server's copy when
  /// the upload lands; a failed upload stays in the not-saved state.
  Future<void> retryUpload() async {
    final recorder = _recorder;
    if (!_localCopy || recorder == null) return;
    if (recorder.clientId != localClientId) return;
    await recorder.retryUpload();
  }

  /// True while a retry of the upload is running.
  bool get retrying => _recorder?.retrying.value ?? false;

  /// Why the newest retry failed, or null.
  Object? get retryError => _recorder?.retryError.value;

  /// Opens the Load info sheet.
  void openLoadInfo() => loadInfoOpen.value = true;

  /// Closes the Load info sheet.
  void closeLoadInfo() => loadInfoOpen.value = false;

  /// Opens the time to recover view.
  void openTimeToRecover() => timeToRecoverOpen.value = true;

  /// Closes the time to recover view.
  void closeTimeToRecover() => timeToRecoverOpen.value = false;

  // --- Served detail values ---------------------------------------------

  /// The workout name: the served sport name, else the strap sport label.
  String get sportName => detail.value?.title ?? '';

  /// The phone catalog sport id, when the row or detail carries one.
  String? get sportId => detail.value?.sportId;

  /// Where this workout came from, from its server id. A phone copy that has
  /// not reached the server is a phone workout by construction.
  ActivityOrigin get origin =>
      activityOrigin(id: detail.value?.id, localPhoneCopy: _localCopy);

  /// True while the page shows the phone's own copy of an unsaved workout.
  bool get isLocalCopy => _localCopy;

  /// The strap sport type; 223 is the strap's own logged movement.
  int? get sportType => detail.value?.sportType;

  /// The sport family behind the workout, preferring [sportId].
  SportFamily? get sportFamily => detail.value?.family;

  /// The screen's slot for the hand note: `workouts.summary.<state>`. The
  /// server writes the line; the phone only reads it.
  String get noteSlot => 'workouts.summary.${state.name}';

  /// The server's hand note for the current state, or null when it sent none.
  String? get note => dayNotes.value?.text(noteSlot);

  DateTime? get startedAt => detail.value?.startedAt;
  DateTime? get endedAt => detail.value?.endedAt;
  int? get durationSec => detail.value?.durationSec;
  int? get distanceM => detail.value?.distanceM;
  List<ActivitySplit>? get splits => detail.value?.splits;
  double? get trainingLoad => detail.value?.trainingLoad;

  double? get loadUsual => detail.value?.loadUsual;

  /// The server's intensity word for the header chip, e.g. `Steady`.
  String? get intensityLabel => detail.value?.intensityLabel;

  /// The server's band word for the load, e.g. `About usual`.
  String? get loadLabel => detail.value?.loadLabel;

  /// True when [calories] is an estimate.
  bool get caloriesEstimated => detail.value?.caloriesEstimated ?? false;

  /// Sessions of this sport in the workout's week.
  int? get weekSessions => detail.value?.weekSessions;

  /// The server's word for the rest after sets, e.g. `9 s faster`.
  String? get avgRestLabel => detail.value?.avgRestLabel;
  double? get trainingEffect => detail.value?.trainingEffect;

  /// The server's word for the training effect; null when none was served.
  String? get trainingEffectLabel => detail.value?.trainingEffectLabel;

  int? get recoveryHours => recoveryHoursFor(
    id: detail.value?.id,
    detailHours: detail.value?.recoveryHours,
    summary: recoverySummary.value,
  );
  int? get hrDropBpm => detail.value?.hrDropBpm;

  /// The server's word for the heart rate drop; null when none was served.
  String? get hrDropLabel => detail.value?.hrDropLabel;

  double? get vo2Max => detail.value?.vo2Max;
  List<ActivityZone> get zones => detail.value?.zones ?? const [];
  ActivityCompare? get compareToLast => detail.value?.compareToLast;

  /// The server's word for the pace move against the last similar workout.
  String? get compareLabel => detail.value?.compareToLast?.label;

  int? get steps => detail.value?.steps;
  int? get calories => detail.value?.calories;
  int? get avgHr => detail.value?.avgHr;
  int? get maxHr => detail.value?.maxHr;
  int? get elevationGainM => detail.value?.elevationGainM;
  int? get avgRestSec => detail.value?.avgRestSec;

  /// The server's date for the compared workout.
  String? get compareDayKey => detail.value?.compareToLast?.dayKey;

  /// This workout's average heart rate minus the compared workout's.
  int? get compareAvgHrDelta => detail.value?.compareToLast?.avgHrDelta;

  /// This workout's lifted kilograms minus the compared workout's.
  int? get compareLiftedKgDelta => detail.value?.compareToLast?.liftedKgDelta;

  // --- Strength ----------------------------------------------------------

  List<ActivitySet> get sets => detail.value?.sets ?? const [];

  /// Total weight lifted in kilograms: the sum of kg times reps over the
  /// sets that were done.
  double get liftedKg {
    var total = 0.0;
    for (final set in sets) {
      if (set.done == false) continue;
      final kg = set.kg;
      final reps = set.reps;
      if (kg == null || reps == null) continue;
      total += kg * reps;
    }
    return total;
  }

  /// Sets done: every set except the ones marked skipped.
  int get setsDone => sets.where((set) => set.done != false).length;

  /// Sets recorded in all.
  int get setsTotal => sets.length;

  /// The sets grouped by exercise, in the order first seen.
  List<WorkoutExerciseSets> get exerciseSets {
    final order = <String?>[];
    final byExercise = <String?, List<ActivitySet>>{};
    for (final set in sets) {
      final key = set.exercise;
      byExercise
          .putIfAbsent(key, () {
            order.add(key);
            return <ActivitySet>[];
          })
          .add(set);
    }
    return [
      for (final key in order)
        WorkoutExerciseSets(exercise: key, sets: byExercise[key]!),
    ];
  }

  // --- HIIT --------------------------------------------------------------

  List<ActivityRound> get rounds => detail.value?.rounds ?? const [];

  /// The round with the highest peak heart rate; the lowest round number
  /// wins a tie. Null when no round carries a peak.
  ActivityRound? get hardestRound {
    ActivityRound? best;
    for (final round in rounds) {
      final bpm = round.bpm;
      if (bpm == null) continue;
      if (best == null || bpm > best.bpm!) {
        best = round;
      } else if (bpm == best.bpm &&
          (round.round ?? 1 << 30) < (best.round ?? 1 << 30)) {
        best = round;
      }
    }
    return best;
  }

  int? get workSec => detail.value?.workSec;
  int? get restSec => detail.value?.restSec;
  int? get avgRestDropBpm => detail.value?.avgRestDropBpm;

  // --- Mind --------------------------------------------------------------

  double? get breathRpm => detail.value?.breathRpm;
  ActivityMindfulWeek? get mindfulWeek => detail.value?.mindfulWeek;

  /// Heart rate at the start of a mind workout, from the series window.
  int? get hrStart => samples.isEmpty ? null : samples.first.bpm;

  /// Heart rate at the end of a mind workout, from the series window.
  int? get hrEnd => samples.isEmpty ? null : samples.last.bpm;

  /// Lowest heart rate inside the workout: from the series window, else the
  /// one served with the workout.
  int? get hrMin {
    if (samples.isEmpty) return detail.value?.minHr;
    var lowest = samples.first.bpm;
    for (final sample in samples) {
      if (sample.bpm < lowest) lowest = sample.bpm;
    }
    return lowest;
  }

  // --- Heart rate and zones ------------------------------------------------

  /// The min under the heart rate chart: the served one, else the window's.
  int? get minHr => detail.value?.minHr ?? hrMin;

  /// The chart's bpm axis, from the workout's min and max; null scales the
  /// line to its own samples.
  (double, double)? get chartBounds {
    final low = minHr;
    final high = maxHr;
    if (low == null || high == null || high <= low) return null;
    return (low.toDouble(), high.toDouble());
  }

  /// The bpm range of [zone] under the personal profile; 0 is below zone 1.
  String zoneRange(int zone) {
    final model =
        _hrZones.current.value?.model ??
        const HrZoneModel(maxHr: defaultMaxHrFallback);
    if (zone <= 0) return '<${model.startBpm(1)}';
    if (zone >= 5) return '${model.startBpm(5)}+';
    return '${model.startBpm(zone)}\u2013${model.startBpm(zone + 1) - 1}';
  }

  /// Opens the heart-rate zones, then reads the page again with them.
  Future<void> openZones() async {
    await Get.toNamed<void>(Routes.hrZones);
    await load();
  }

  /// The server's line for this workout, or null when it sent none.
  String? get workoutNote {
    final workoutId = detail.value?.id;
    return workoutId == null
        ? null
        : dayNotes.value?.text('day-details.activity.$workoutId');
  }

  // --- Time to recover -----------------------------------------------------

  /// Hours of recovery left for this workout's window, from the recovery
  /// summary read; null when the read failed or has not answered.
  int? get recoveryHoursLeft => recoverySummary.value?.hoursLeft;

  /// The instant this workout's recovery completes.
  DateTime? get recoveryReadyAt => recoverySummary.value?.readyAt;

  /// Whether the recovery summary read failed.
  bool get recoveryFailed =>
      recoverySummary.value == null && status.value == LoadStatus.ready;

  // --- Internals -----------------------------------------------------------

  Future<void> _loadNotes(String dayKey, int generation) async {
    try {
      final notes = await _notes.fetchDay(dayKey);
      if (generation != _generation) return;
      dayNotes.value = notes;
    } catch (error) {
      if (generation != _generation) return;
      AppLogger.instance.log(
        'Workout summary notes did not load',
        tag: 'workouts',
        error: error,
      );
      dayNotes.value = null;
    }
  }

  Future<void> _loadSamples(ActivityDetail loaded, int generation) async {
    try {
      final all = await _series.fetchHeartRateForDay(loaded.dayKey);
      if (generation != _generation) return;
      final served = [
        for (final sample in all)
          if (!sample.sampledAt.isBefore(loaded.startedAt) &&
              !sample.sampledAt.isAfter(loaded.endedAt))
            sample,
      ];
      // The strap's minutes arrive with its next sync.
      samples.assignAll(served.isEmpty ? _phoneSamples() : served);
      _samplesFailed = false;
    } catch (error) {
      if (generation != _generation) return;
      AppLogger.instance.log(
        'Workout summary heart rate did not load',
        tag: 'workouts',
        error: error,
      );
      samples.clear();
      _samplesFailed = true;
    }
  }

  Future<void> _loadRecovery(String dayKey, int generation) async {
    try {
      final summary = await _recovery.fetchDay(dayKey);
      if (generation != _generation) return;
      recoverySummary.value = summary;
    } catch (error) {
      if (generation != _generation) return;
      AppLogger.instance.log(
        'Workout summary recovery did not load',
        tag: 'workouts',
        error: error,
      );
      recoverySummary.value = null;
    }
  }

  /// True for a mind and body sport: the catalog sport behind [sportId] or
  /// the strap type is in the mindBody family.
  bool _isMind(ActivityDetail loaded) => activityIsMind(
    title: loaded.title,
    sportType: loaded.sportType,
    sportId: loaded.sportId,
  );

  /// True when the mind heart rate read failed.
  bool get mindSeriesFailed => _samplesFailed;

  /// The injected clock, for the view's now based values.
  DateTime get now => _now();

  // --- Phone copy ---------------------------------------------------------

  /// The readings the phone kept of this workout; empty once it dropped them.
  List<HeartRateSample> _phoneSamples() {
    final clientId = localClientId;
    final recording = clientId == null
        ? null
        : _recorder?.localRecording(clientId);
    if (recording == null) return const [];
    final session = recording.session;
    final dayKey = dayKeyFor(istWallClock(session.startedAt));
    return [
      for (final sample in session.hrSamples)
        HeartRateSample(dayKey: dayKey, sampledAt: sample.at, bpm: sample.hr),
    ];
  }

  /// Reads the finished workout from the recorder, or from its storage when
  /// the recording already left memory, into the same detail shape the
  /// server serves.
  Future<void> _loadLocal(int generation) async {
    final clientId = localClientId;
    final recording = clientId == null
        ? null
        : _recorder?.localRecording(clientId);
    if (generation != _generation) return;
    if (recording == null) {
      _localCopy = false;
      status.value = LoadStatus.failed;
      detail.value = _lastGood;
      return;
    }
    final local = _localDetail(recording);
    _localCopy = true;
    samples.assignAll(_phoneSamples());
    detail.value = local;
    status.value = LoadStatus.ready;
    await _loadNotes(local.dayKey, generation);
  }

  ActivityDetail _localDetail(WorkoutRecording recording) {
    final session = recording.session;
    final startedAt = session.startedAt;
    final endedAt = session.endedAt ?? startedAt;
    return ActivityDetail(
      kind: ActivityKind.workout,
      dayKey: dayKeyFor(istWallClock(startedAt)),
      startedAt: startedAt,
      endedAt: endedAt,
      durationSec:
          session.elapsedSec ?? endedAt.difference(startedAt).inSeconds,
      sportType: 0,
      sportName: '',
      sportId: session.sportId,
      hasDetail: true,
      distanceM: session.distanceM,
      calories: recording.kcal,
      avgHr: recording.avgBpm,
      maxHr: recording.peakBpm,
      zones: _localZones(recording),
      splits: _localSplits(recording),
      steps: session.steps,
    );
  }

  List<ActivityZone> _localZones(WorkoutRecording recording) {
    final seconds = recording.zoneSeconds.isNotEmpty
        ? recording.zoneSeconds
        : [for (final minutes in recording.zoneMinutes) minutes * 60];
    if (seconds.isEmpty || seconds.every((value) => value <= 0)) {
      return const <ActivityZone>[];
    }
    return [
      for (var index = 0; index < seconds.length; index++)
        ActivityZone(zone: index + 1, sec: seconds[index]),
    ];
  }

  /// Full-kilometre splits from the phone's GPS points, with the zone of the
  /// heart rate at each kilometre.
  List<ActivitySplit> _localSplits(WorkoutRecording recording) {
    final session = recording.session;
    final points = session.gps;
    final total = session.distanceM;
    if (total == null || total < 1000 || points.length < 2) {
      return const <ActivitySplit>[];
    }
    final fullKm = total ~/ 1000;
    final track = <({DateTime at, double distanceM, int? hr})>[];
    var cumulative = 0.0;
    for (var index = 0; index < points.length; index++) {
      final point = points[index];
      final stored = point.distanceM;
      if (stored != null) {
        cumulative = stored.toDouble();
      } else if (index > 0) {
        final previous = points[index - 1];
        cumulative += WorkoutTrackMath.haversineM(
          lat1: previous.lat,
          lng1: previous.lng,
          lat2: point.lat,
          lng2: point.lng,
        );
      }
      track.add((at: point.at, distanceM: cumulative, hr: point.hr));
    }
    final splits = <ActivitySplit>[];
    var km = 1;
    var lastAt = track.first.at;
    for (var index = 1; index < track.length && km <= fullKm; index++) {
      final from = track[index - 1];
      final to = track[index];
      if (to.distanceM <= from.distanceM) continue;
      while (km <= fullKm && km * 1000.0 <= to.distanceM) {
        final target = km * 1000.0;
        final fraction =
            ((target - from.distanceM) / (to.distanceM - from.distanceM)).clamp(
              0.0,
              1.0,
            );
        final crossing = from.at.add(
          Duration(
            milliseconds: (to.at.difference(from.at).inMilliseconds * fraction)
                .round(),
          ),
        );
        final elapsed = crossing.difference(lastAt).inSeconds;
        final hr = to.hr ?? from.hr ?? _nearestHr(session.hrSamples, crossing);
        splits.add(
          ActivitySplit(
            km: km,
            sec: elapsed < 0 ? 0 : elapsed,
            zone: recording.zones.model.liveZoneOf(hr),
          ),
        );
        lastAt = crossing;
        km++;
      }
    }
    return splits;
  }

  static int? _nearestHr(List<WorkoutHrSample> samples, DateTime at) {
    if (samples.isEmpty) return null;
    var best = samples.first;
    var bestDiff = best.at.difference(at).inMilliseconds.abs();
    for (final sample in samples) {
      final diff = sample.at.difference(at).inMilliseconds.abs();
      if (diff < bestDiff) {
        best = sample;
        bestDiff = diff;
      }
    }
    return best.hr;
  }
}
