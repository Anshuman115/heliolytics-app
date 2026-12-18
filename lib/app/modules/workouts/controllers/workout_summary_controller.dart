import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/activity_detail.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/edit_workout_request.dart';
import 'package:heliolytics/app/data/models/hr_sample.dart';
import 'package:heliolytics/app/data/models/recovery_time_summary.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/recovery_time_summary_service.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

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
/// failed when the read threw and nothing good is loaded; offline while the
/// phone is offline and this controller still holds the last good detail of
/// this id; loadInfo while the Load info sheet is open; timeToRecover while
/// the time to recover view is open; noHrReadings when the detail carries no
/// heart rate at all; then the sport kind: strength when sets are present,
/// HIIT rounds when rounds are present, mind for a mind and body sport, and
/// run otherwise.
class WorkoutSummaryController extends GetxController {
  WorkoutSummaryController({
    required this.id,
    required ActivitiesService activities,
    required NotesService notes,
    required MetricSeriesService series,
    required RecoveryTimeSummaryService recovery,
    required ConnectivityState connectivity,
    DateTime Function()? now,
  }) : _activities = activities,
       _notes = notes,
       _series = series,
       _recovery = recovery,
       _connectivity = connectivity,
       _now = now ?? DateTime.now;

  /// The activity id the page was opened for.
  final String id;

  final ActivitiesService _activities;
  final NotesService _notes;
  final MetricSeriesService _series;
  final RecoveryTimeSummaryService _recovery;
  final ConnectivityState _connectivity;
  final DateTime Function() _now;

  final status = LoadStatus.loading.obs;
  final detail = Rxn<ActivityDetail>();
  final dayNotes = Rxn<DayNotes>();
  final recoverySummary = Rxn<RecoveryTimeSummary>();
  final loadInfoOpen = false.obs;
  final timeToRecoverOpen = false.obs;

  ActivityDetail? _lastGood;
  List<HeartRateSample> _mindSamples = const [];
  bool _mindSamplesFailed = false;
  int _generation = 0;
  StreamSubscription<String>? _activityChanges;

  @override
  void onInit() {
    super.onInit();
    _activityChanges = _activities.changes.listen((changed) {
      final key = detail.value?.dayKey ?? _lastGood?.dayKey;
      if (key == null || changed != key) return;
      unawaited(load());
    });
    unawaited(load());
  }

  @override
  void onClose() {
    unawaited(_activityChanges?.cancel());
    super.onClose();
  }

  /// Reads the workout detail and, in parallel, the day's hand notes. A mind
  /// workout also reads the day heart rate series for its window. A failed
  /// note read leaves the notes null; a failed series read leaves the mind
  /// heart rate values null; neither fails the screen. A failed detail read
  /// keeps the last good detail, so Retry and the offline state still have
  /// something to show.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    detail.value = null;
    dayNotes.value = null;
    recoverySummary.value = null;
    _mindSamples = const [];
    _mindSamplesFailed = false;

    final ActivityDetail loaded;
    try {
      loaded = await _activities.fetchDetail(id);
    } catch (_) {
      if (generation != _generation) return;
      status.value = LoadStatus.failed;
      detail.value = _lastGood;
      return;
    }
    if (generation != _generation) return;
    _lastGood = loaded;
    detail.value = loaded;
    status.value = LoadStatus.ready;

    final notesLoad = _loadNotes(loaded.dayKey, generation);
    final seriesLoad = _isMind(loaded)
        ? _loadMindSamples(loaded, generation)
        : Future<void>.value();
    final recoveryLoad = _loadRecovery(loaded.dayKey, generation);
    await Future.wait<void>([notesLoad, seriesLoad, recoveryLoad]);
  }

  /// The page state OpenPencil names, in the documented priority order.
  WorkoutSummaryState get state {
    if (status.value == LoadStatus.loading && detail.value == null) {
      return WorkoutSummaryState.loading;
    }
    final loaded = detail.value;
    if (loaded == null) return WorkoutSummaryState.failed;
    if (status.value == LoadStatus.failed) {
      return _connectivity.offline.value
          ? WorkoutSummaryState.offline
          : WorkoutSummaryState.failed;
    }
    if (_connectivity.offline.value && loaded.id == id) {
      return WorkoutSummaryState.offline;
    }
    if (loadInfoOpen.value) return WorkoutSummaryState.loadInfo;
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

  /// Opens Edit workout to trim the recorded workout's times.
  void openEdit() {
    final loaded = detail.value;
    if (loaded == null) return;
    Get.toNamed<void>(
      Routes.editWorkout,
      arguments: EditWorkoutRequest.trim(
        id: loaded.id ?? id,
        dayKey: loaded.dayKey,
        start: loaded.startedAt,
        end: loaded.endedAt,
        maxHr: loaded.maxHr,
        samples: _mindSamples,
      ),
    );
  }

  /// Opens the delete confirm over the workout summary.
  void openDelete() {
    final loaded = detail.value;
    if (loaded == null) return;
    Get.toNamed<void>(
      Routes.editWorkout,
      arguments: EditWorkoutRequest.delete(
        id: loaded.id ?? id,
        dayKey: loaded.dayKey,
      ),
    );
  }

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

  /// The strap sport type; 223 is the strap's own logged movement.
  int? get sportType => detail.value?.sportType;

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

  int? get recoveryHours => detail.value?.recoveryHours;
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
  int? get hrStart => _mindSamples.isEmpty ? null : _mindSamples.first.bpm;

  /// Heart rate at the end of a mind workout, from the series window.
  int? get hrEnd => _mindSamples.isEmpty ? null : _mindSamples.last.bpm;

  /// Lowest heart rate inside a mind workout, from the series window.
  int? get hrMin {
    if (_mindSamples.isEmpty) return null;
    var lowest = _mindSamples.first.bpm;
    for (final sample in _mindSamples) {
      if (sample.bpm < lowest) lowest = sample.bpm;
    }
    return lowest;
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

  Future<void> _loadMindSamples(ActivityDetail loaded, int generation) async {
    try {
      final all = await _series.fetchHeartRateForDay(loaded.dayKey);
      if (generation != _generation) return;
      _mindSamples = [
        for (final sample in all)
          if (!sample.sampledAt.isBefore(loaded.startedAt) &&
              !sample.sampledAt.isAfter(loaded.endedAt))
            sample,
      ];
      _mindSamplesFailed = false;
    } catch (error) {
      if (generation != _generation) return;
      AppLogger.instance.log(
        'Workout summary heart rate did not load',
        tag: 'workouts',
        error: error,
      );
      _mindSamples = const [];
      _mindSamplesFailed = true;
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

  /// True for a mind and body sport: the catalog sport behind the strap type
  /// is in the mindBody family.
  bool _isMind(ActivityDetail loaded) {
    final sport = sportForStrapType(loaded.sportType);
    return sport?.family == SportFamily.mindBody;
  }

  /// True when the mind heart rate read failed.
  bool get mindSeriesFailed => _mindSamplesFailed;

  /// The injected clock, for the view's now based values.
  DateTime get now => _now();
}
