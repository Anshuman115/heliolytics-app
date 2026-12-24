import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/vo2_max_day.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';

/// The VO2 max page states.
enum Vo2MaxPageState { loading, failed, offline, ready }

/// Health metrics › VO2 max: the headline and where it comes from, the band
/// scale, the profile estimate, the strap workouts and the last 30 days.
class Vo2MaxController extends GetxController {
  Vo2MaxController({
    required String dayKey,
    required HealthMetricsService healthMetrics,
    required NotesService notes,
    required ConnectivityState connectivity,
  }) : dayKey = dayKey.obs,
       _health = healthMetrics,
       _notes = notes,
       _connectivity = connectivity;

  /// The hand note slot for this row.
  static const String noteSlot = 'health-metrics.vo2-max';

  final HealthMetricsService _health;
  final NotesService _notes;
  final ConnectivityState _connectivity;

  /// The day this page shows; [setDay] moves it.
  final RxString dayKey;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<Vo2MaxDay> vo2Max = Rxn<Vo2MaxDay>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// True while the source sheet is open.
  final RxBool sourceSheetOpen = false.obs;

  /// Counts loads so a slow earlier day cannot replace a newer one.
  int _generation = 0;

  /// The server's hand note for the loaded screen, or null when it has none.
  String? get note => dayNotes.value?.text(noteSlot);

  Vo2MaxPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return Vo2MaxPageState.loading;
      case LoadStatus.failed:
        return Vo2MaxPageState.failed;
      case LoadStatus.ready:
        break;
    }
    if (vo2Max.value == null) return Vo2MaxPageState.failed;
    if (_connectivity.offline.value) return Vo2MaxPageState.offline;
    return Vo2MaxPageState.ready;
  }

  Vo2MaxDay? get day => vo2Max.value;

  /// The bands under the hero value, low to top.
  List<Vo2MaxBand> get bands => day?.scale?.bands ?? const [];

  /// The scale band the headline falls in; null without a band or a matching
  /// label.
  int? get bandIndex {
    final label = day?.band?.label;
    if (label == null) return null;
    final index = bands.indexWhere((entry) => entry.label == label);
    return index < 0 ? null : index;
  }

  /// The strap workouts with a value, newest first.
  List<Vo2MaxSource> get sources => day?.sources ?? const [];

  /// The workout behind a `strap_workout` headline, when it is listed.
  Vo2MaxSource? get headlineWorkout =>
      sources.firstWhereOrNull((source) => source.activityId == day?.activityId);

  /// The last 30 days, oldest first.
  List<Vo2MaxDayTotal> get totals30 => day?.totals30 ?? const [];

  /// True when any of the last 30 days has a workout value to draw.
  bool get hasTrend => totals30.any((total) => total.value != null);

  /// `09:40`, the saved copy's IST time while offline.
  String? get savedCopyClock {
    final saved = _connectivity.savedCopyAt.value;
    return saved == null ? null : formatWallClock(istWallClock(saved));
  }

  @override
  void onInit() {
    super.onInit();
    if (dayKey.value.isEmpty) dayKey.value = todayDayKey();
    unawaited(load());
  }

  /// Moves the page to [day] and reads it again. The sheet closes with the
  /// move.
  Future<void> setDay(String day) async {
    if (day == dayKey.value) return;
    dayKey.value = day;
    sourceSheetOpen.value = false;
    await load();
  }

  void retry() => unawaited(load());

  /// Opens the sources sheet; with no workouts there is nothing to list.
  void openSourceSheet() {
    if (sources.isEmpty) return;
    sourceSheetOpen.value = true;
  }

  void closeSourceSheet() => sourceSheetOpen.value = false;

  /// Reads the day's value and the hand note beside it. A note failure leaves
  /// the note null and is logged; only the value decides the failed state.
  Future<void> load() async {
    final generation = ++_generation;
    final key = dayKey.value;
    status.value = LoadStatus.loading;
    final notes = _readNotes(generation, key);
    try {
      final day = await _health.fetchVo2Max(key);
      if (generation != _generation) return;
      vo2Max.value = day;
      status.value = LoadStatus.ready;
    } catch (_) {
      if (generation != _generation) return;
      status.value = LoadStatus.failed;
    }
    await notes;
  }

  Future<void> _readNotes(int generation, String key) async {
    try {
      final notes = await _notes.fetchDay(key);
      if (generation != _generation || key != dayKey.value) return;
      dayNotes.value = notes;
    } catch (error) {
      AppLogger.instance.log(
        'VO2 max notes failed',
        tag: 'health-metrics',
        error: error,
      );
    }
  }
}
