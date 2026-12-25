import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/habit_age_week.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';

/// The Habit Age page states.
enum HabitAgePageState { loading, failed, offline, withheld, estimate }

/// The pace of aging as a word: below one year a year is slower, exactly one
/// is the same and above one is faster.
enum HabitAgePace { slower, same, faster }

/// Health metrics › Habit Age: the Sunday estimate, its range and pace, the six
/// habits behind it, or why it is withheld.
class HabitAgeController extends GetxController {
  HabitAgeController({
    required this.dayKey,
    required HealthMetricsService healthMetrics,
    required NotesService notes,
    required ConnectivityState connectivity,
  }) : _health = healthMetrics,
       _notes = notes,
       _connectivity = connectivity;

  /// The hand note slot for this row.
  static const String noteSlot = 'health-metrics.habit-age';

  /// The day this page shows; the server answers with its Sunday.
  final String dayKey;

  final HealthMetricsService _health;
  final NotesService _notes;
  final ConnectivityState _connectivity;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<HabitAgeWeek> habitAge = Rxn<HabitAgeWeek>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// True while the info sheet is over the page.
  final RxBool infoOpen = false.obs;

  /// Bumped by every [load]; a read that finishes after a newer one started
  /// writes nothing, so a stale reply never replaces the newer week.
  int _generation = 0;

  /// The server's hand note for the loaded screen, or null when it has none.
  String? get note => dayNotes.value?.text(noteSlot);

  HabitAgePageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return HabitAgePageState.loading;
      case LoadStatus.failed:
        return HabitAgePageState.failed;
      case LoadStatus.ready:
        break;
    }
    final week = habitAge.value;
    if (week == null) return HabitAgePageState.failed;
    if (_connectivity.offline.value) return HabitAgePageState.offline;
    return week.withheld == null
        ? HabitAgePageState.estimate
        : HabitAgePageState.withheld;
  }

  /// The pace as a word, or null while the pace is unknown.
  HabitAgePace? get paceWord {
    final pace = habitAge.value?.pace;
    if (pace == null) return null;
    if (pace < 1) return HabitAgePace.slower;
    if (pace > 1) return HabitAgePace.faster;
    return HabitAgePace.same;
  }

  /// `09:40`, the saved copy's IST time while offline.
  String? get savedCopyClock {
    final saved = _connectivity.savedCopyAt.value;
    return saved == null ? null : formatWallClock(istWallClock(saved));
  }

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  void retry() => unawaited(load());

  void openInfo() => infoOpen.value = true;

  void closeInfo() => infoOpen.value = false;

  /// Reads the estimate and the hand note. A note failure logs and leaves the
  /// note null; only the estimate decides the page state.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    final notes = _readNotes(generation);
    try {
      final week = await _health.fetchHabitAge(dayKey);
      if (generation != _generation) return;
      habitAge.value = week;
      status.value = LoadStatus.ready;
    } catch (_) {
      if (generation != _generation) return;
      status.value = LoadStatus.failed;
    }
    await notes;
  }

  Future<void> _readNotes(int generation) async {
    try {
      final notes = await _notes.fetchDay(dayKey);
      if (generation == _generation) dayNotes.value = notes;
    } catch (error) {
      AppLogger.instance.log(
        'Habit Age notes failed',
        tag: 'health-metrics',
        error: error,
      );
    }
  }
}
