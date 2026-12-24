import 'dart:async';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/distance_day.dart';
import 'package:heliolytics/data/models/steps.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/modules/health_metrics/controllers/metric_span.dart';
import 'package:heliolytics/data/services/health/steps_service.dart';

/// The Distance page states OpenPencil draws (`health-metrics/distance-strap`).
enum DistancePageState {
  loading,
  failed,
  offline,
  strapOnly,
  fromRoute,
  dayTotal,
}

/// Health metrics › Distance: the day's total split by phone route and strap,
/// the source row behind a route hour, and the last 30 days.
class DistanceController extends GetxController {
  DistanceController({
    required String dayKey,
    required HealthMetricsService healthMetrics,
    required StepsService steps,
    required ActivitiesService activities,
    required NotesService notes,
    required ConnectivityState connectivity,
  }) : dayKey = dayKey.obs,
       _health = healthMetrics,
       _steps = steps,
       _activities = activities,
       _notes = notes,
       _connectivity = connectivity;

  /// The hand note slot for this row.
  static const String noteSlot = 'health-metrics.distance';

  static final DateFormat _dayFormat = DateFormat('EEE d MMM');

  final HealthMetricsService _health;
  final StepsService _steps;
  final ActivitiesService _activities;
  final NotesService _notes;
  final ConnectivityState _connectivity;

  /// The day this page shows; [setDay] moves it.
  final RxString dayKey;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<DistanceDay> distance = Rxn<DistanceDay>();

  /// The range above the page.
  final Rx<MetricSpan> span = MetricSpan.day.obs;
  final Rxn<StepsDay> steps = Rxn<StepsDay>();
  final RxList<ActivityMetric> activities = <ActivityMetric>[].obs;
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// Counts loads so a slow earlier day cannot replace a newer one.
  int _generation = 0;

  /// The server's hand note for the loaded screen, or null when it has none.
  String? get note => dayNotes.value?.text(noteSlot);

  /// The page state OpenPencil names, in a fixed priority order: the request first,
  /// then the saved copy, then whether any hour came from the phone's route,
  /// then whether the route hour has a workout to draw.
  DistancePageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return DistancePageState.loading;
      case LoadStatus.failed:
        return DistancePageState.failed;
      case LoadStatus.ready:
        break;
    }
    if (distance.value == null) return DistancePageState.failed;
    if (_connectivity.offline.value) return DistancePageState.offline;
    if (!hasRoute) return DistancePageState.strapOnly;
    if (routeActivity == null) return DistancePageState.dayTotal;
    return DistancePageState.fromRoute;
  }

  DistanceDay? get day => distance.value;

  /// The day's distance in metres.
  double? get totalM => day?.totalM;

  /// The distance that came from the phone's route.
  double get routeM => hourly.fold<double>(0, (sum, hour) => sum + hour.routeM);

  /// The distance that came from the strap.
  double get strapM => hourly.fold<double>(0, (sum, hour) => sum + hour.strapM);

  /// `8.4`, the day's distance in km to one decimal.
  double? get totalKm {
    final total = totalM;
    return total == null ? null : _km(total);
  }

  /// `5.9`, the route distance in km to one decimal.
  double get routeKm => _km(routeM);

  /// `2.5`, the strap distance in km to one decimal.
  double get strapKm => _km(strapM);

  /// True when any hour came from the phone's route.
  bool get hasRoute => hourly.any((hour) => hour.routeM > 0);

  List<DistanceHour> get hourly => day?.hourly ?? const [];

  List<DistanceDayTotal> get totals30 => day?.totals30 ?? const [];

  /// The workout whose id the day's route ids name, or null while the
  /// activities read has not answered or has no match.
  ActivityMetric? get routeActivity {
    final ids = day?.routeIds ?? const <String>[];
    if (ids.isEmpty) return null;
    for (final activity in activities) {
      if (activity.id != null && ids.contains(activity.id)) return activity;
    }
    return null;
  }

  /// `07:10`, the route workout's start in IST.
  String? get routeStartClock {
    final started = routeActivity?.startedAt;
    return started == null ? null : formatWallClock(istWallClock(started));
  }

  /// `07:52`, the route workout's end in IST.
  String? get routeEndClock {
    final ended = routeActivity?.endedAt;
    return ended == null ? null : formatWallClock(istWallClock(ended));
  }

  /// The day's steps, the count the strap-only state names.
  int get stepsTotal =>
      steps.value?.hourly.fold<int>(0, (sum, value) => sum + value) ?? 0;

  /// `09:40`, the saved copy's IST time while offline.
  String? get savedCopyClock {
    final saved = _connectivity.savedCopyAt.value;
    return saved == null ? null : formatWallClock(istWallClock(saved));
  }

  /// True when the page shows today, where the next arrow stops.
  bool get isToday => dayKey.value == todayDayKey();

  /// `MON 30 NOV`, the selected day as OpenPencil writes it.
  String get dayLabel {
    try {
      return _dayFormat.format(dayKeyToDate(dayKey.value)).toUpperCase();
    } on FormatException {
      return dayKey.value.toUpperCase();
    }
  }

  @override
  void onInit() {
    super.onInit();
    if (dayKey.value.isEmpty) dayKey.value = todayDayKey();
    unawaited(load());
  }

  /// Moves the page to [day] and reads it again.
  Future<void> setDay(String day) async {
    if (day == dayKey.value) return;
    dayKey.value = day;
    await load();
  }

  Future<void> previousDay() => setDay(shiftDayKey(dayKey.value, -1));

  Future<void> nextDay() =>
      isToday ? Future<void>.value() : setDay(shiftDayKey(dayKey.value, 1));

  void retry() => unawaited(load());

  /// Reads the day's distance as the page's required data, and the steps, the
  /// activities and the note beside it. Only the distance read decides the
  /// page's failed state; the others leave their value empty and are logged.
  /// Starting a load clears the side reads of the day it replaces, so the new
  /// day never renders the prior day's steps, activities or note, and a
  /// failed side read leaves its value empty rather than the old day's.
  Future<void> load() async {
    final generation = ++_generation;
    final key = dayKey.value;
    status.value = LoadStatus.loading;
    steps.value = null;
    activities.clear();
    dayNotes.value = null;
    final stepsRead = _readSteps(generation, key);
    final activitiesRead = _readActivities(generation, key);
    final notes = _readNotes(generation, key);
    try {
      final day = await _health.fetchDistance(key);
      if (generation != _generation) return;
      distance.value = day;
      status.value = LoadStatus.ready;
    } catch (_) {
      if (generation != _generation) return;
      status.value = LoadStatus.failed;
    }
    await Future.wait([stepsRead, activitiesRead, notes]);
  }

  double _km(double metres) => (metres / 100).round() / 10;

  Future<void> _readSteps(int generation, String key) async {
    try {
      final day = await _steps.fetchDay(key);
      if (generation != _generation || key != dayKey.value) return;
      steps.value = day;
    } catch (error) {
      AppLogger.instance.log(
        'Distance steps failed',
        tag: 'health-metrics',
        error: error,
      );
    }
  }

  Future<void> _readActivities(int generation, String key) async {
    try {
      final rows = await _activities.fetchDay(key);
      if (generation != _generation || key != dayKey.value) return;
      activities.assignAll(rows);
    } catch (error) {
      AppLogger.instance.log(
        'Distance activities failed',
        tag: 'health-metrics',
        error: error,
      );
    }
  }

  Future<void> _readNotes(int generation, String key) async {
    try {
      final notes = await _notes.fetchDay(key);
      if (generation != _generation || key != dayKey.value) return;
      dayNotes.value = notes;
    } catch (error) {
      AppLogger.instance.log(
        'Distance notes failed',
        tag: 'health-metrics',
        error: error,
      );
    }
  }
}
