import 'dart:async';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/recovery_time_summary.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/recovery_time_summary_service.dart';

/// The Time to recover page states OpenPencil draws
/// (`health-metrics/time-to-recover`).
enum TimeToRecoverPageState {
  loading,
  failed,
  offline,
  noWorkout,
  perWorkout,
  recovered,
  hoursLeft,
}

/// One row of the recent workouts list: a workout and the hours it still
/// needs at the moment the page is read.
class RecoveryWorkoutRow {
  const RecoveryWorkoutRow({required this.workout, this.hoursLeft});

  final RecoveryWorkout workout;

  /// Hours left at the read moment, rounded up; null once the window closed,
  /// which the row draws as Done.
  final int? hoursLeft;

  String get title => workout.title;

  ActivityKind get kind => workout.kind;

  bool get isAuto => workout.isAuto;

  DateTime get endedAt => workout.endedAt;

  int get windowHours => workout.windowHours;

  bool get done => hoursLeft == null;
}

/// Health metrics › Time to recover: the window the longest workout sets,
/// the hours left and each recent workout's own window.
class TimeToRecoverController extends GetxController {
  TimeToRecoverController({
    required String dayKey,
    required RecoveryTimeSummaryService summary,
    required NotesService notes,
    required ConnectivityState connectivity,
    DateTime Function()? now,
  }) : dayKey = dayKey.obs,
       _summary = summary,
       _notes = notes,
       _connectivity = connectivity,
       _clock = now ?? DateTime.now;

  /// The data note slot for a window with 6 hours or more left.
  static const String hoursLeftSlot =
      'health-metrics.time-to-recover.hours-left';

  static final DateFormat _clockFormat = DateFormat('HH:mm');

  final RecoveryTimeSummaryService _summary;
  final NotesService _notes;
  final ConnectivityState _connectivity;
  final DateTime Function() _clock;

  /// The day this page shows.
  final RxString dayKey;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<RecoveryTimeSummary> summary = Rxn<RecoveryTimeSummary>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// True while the recent workouts list is open.
  final RxBool showWorkouts = false.obs;

  int _generation = 0;

  /// The page state OpenPencil names, in a fixed priority order: the request first,
  /// then the saved copy, then a day with no workout, then the opened
  /// workouts list, then the recovered and hours-left states.
  TimeToRecoverPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return TimeToRecoverPageState.loading;
      case LoadStatus.failed:
      case LoadStatus.notConfigured:
        return TimeToRecoverPageState.failed;
      case LoadStatus.ready:
        break;
    }
    if (summary.value == null) return TimeToRecoverPageState.failed;
    if (_connectivity.offline.value) return TimeToRecoverPageState.offline;
    if (!hasWorkout) return TimeToRecoverPageState.noWorkout;
    if (showWorkouts.value) return TimeToRecoverPageState.perWorkout;
    if (recovered) return TimeToRecoverPageState.recovered;
    return TimeToRecoverPageState.hoursLeft;
  }

  /// True when a workout sets the recovery value.
  bool get hasWorkout => summary.value?.hasWorkout ?? false;

  /// Hours of recovery left; null while recovered or with no workout.
  int? get hoursLeft => summary.value?.hoursLeft;

  /// The instant the recovery is complete.
  DateTime? get readyAt => summary.value?.readyAt;

  /// The window's length in hours.
  int? get windowHours => summary.value?.windowHours;

  /// Hours of the window already used.
  int? get hoursDone => summary.value?.hoursDone;

  bool get recovered => summary.value?.recovered ?? false;

  /// The workout whose recovery sets the current value.
  String? get workoutId => summary.value?.workoutId;

  /// The day's newest workouts, newest first.
  List<RecoveryWorkout> get workouts =>
      summary.value?.workouts ?? const <RecoveryWorkout>[];

  /// The workout behind the served values: the listed one the served id
  /// names, else the row the route sends for it.
  RecoveryWorkout? get sourceWorkout {
    final id = workoutId;
    if (id != null) {
      for (final workout in workouts) {
        if (workout.id == id) return workout;
      }
    }
    return summary.value?.sourceWorkout;
  }

  /// The listed workout with the longest window, which sets the day.
  RecoveryWorkout? get longestWorkout => summary.value?.longestWorkout;

  /// The recent workouts with the hours each still needs at this moment.
  List<RecoveryWorkoutRow> get workoutRows {
    final now = _clock();
    return [
      for (final workout in workouts)
        RecoveryWorkoutRow(
          workout: workout,
          hoursLeft: workout.hoursLeftAt(now),
        ),
    ];
  }

  /// True when the phone reports no network; the failed notice reads it to
  /// pick its line.
  bool get phoneOffline => _connectivity.offline.value;

  /// The server's note for this row; null when the server sends none. The
  /// note table decides when a line exists.
  String? get note => dayNotes.value?.text(hoursLeftSlot);

  /// `09:40`, the saved copy's IST time while offline.
  String? get savedCopyClock {
    final saved = _connectivity.savedCopyAt.value;
    return saved == null ? null : _clockFormat.format(istWallClock(saved));
  }

  @override
  void onInit() {
    super.onInit();
    if (dayKey.value.isEmpty) dayKey.value = todayDayKey();
    unawaited(load());
  }

  void toggleWorkouts() => showWorkouts.toggle();

  void retry() => unawaited(load());

  /// Reads the served window, the day's workouts and the hand note. Any
  /// failure reads the whole row as failed; there is no partial summary.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    final key = dayKey.value;
    final notes = _readNotes(key, generation);
    try {
      final loaded = await _summary.fetchDay(key);
      if (generation != _generation) return;
      summary.value = loaded;
      status.value = LoadStatus.ready;
    } on ApiException catch (error) {
      if (generation != _generation) return;
      status.value = error.type == ApiFailureType.notConfigured
          ? LoadStatus.notConfigured
          : LoadStatus.failed;
    } catch (_) {
      if (generation != _generation) return;
      status.value = LoadStatus.failed;
    }
    await notes;
  }

  Future<void> _readNotes(String key, int generation) async {
    try {
      final notes = await _notes.fetchDay(key);
      if (generation == _generation && key == dayKey.value) {
        dayNotes.value = notes;
      }
    } catch (error) {
      AppLogger.instance.log(
        'Time to recover notes failed',
        tag: 'health-metrics',
        error: error,
      );
    }
  }
}
