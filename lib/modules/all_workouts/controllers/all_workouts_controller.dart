import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/personal_best.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/core/widgets/components/td_dot.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';

/// The sport filter chips OpenPencil draws on All workouts.
enum AllWorkoutsFilter {
  all(null, 'All', ''),
  badminton('badminton', 'Badminton', 'badminton'),
  run('run', 'Run', 'run'),
  walk('walk', 'Walk', 'walk'),
  strength('strength', 'Strength', 'strength'),
  yoga('yoga', 'Yoga', 'yoga');

  const AllWorkoutsFilter(this.sport, this.label, this.matchWord);

  /// The `sport` query value; null for All.
  final String? sport;

  /// The chip label.
  final String label;

  /// The word a served row's title carries for this sport, used when the
  /// server answers without narrowing.
  final String matchWord;
}

/// The All workouts states OpenPencil draws.
enum AllWorkoutsState { list, empty, filtered, loading, error, offline }

/// One day's rows in the list, newest day first.
class AllWorkoutsDayGroup {
  const AllWorkoutsDayGroup({required this.dayKey, required this.rows});

  final String dayKey;
  final List<ActivityMetric> rows;
}

/// Workouts › All workouts: the last 30 days of served activities, newest
/// first, with a sport filter and the 30-day count.
///
/// State priority, strongest first: loading while the read runs; error when
/// the read failed; offline while the phone shows a saved copy; empty when no
/// row matches; filtered while a sport chip is selected; list otherwise.
class AllWorkoutsController extends GetxController {
  AllWorkoutsController({
    required ActivitiesService activities,
    required ConnectivityState connectivity,
    DateTime Function()? now,
  }) : _activities = activities,
       _connectivity = connectivity,
       _now = now ?? DateTime.now;

  /// The most days the page reads back, today included.
  static const int windowDays = 30;

  /// The number of recent-day dots the hero draws.
  static const int recentDayDots = 10;

  final ActivitiesService _activities;
  final ConnectivityState _connectivity;
  final DateTime Function() _now;

  final status = LoadStatus.loading.obs;
  final filter = AllWorkoutsFilter.all.obs;
  final activities = <ActivityMetric>[].obs;
  final bests = <PersonalBest>[].obs;

  int _generation = 0;
  int _bestsGeneration = 0;
  StreamSubscription<String>? _activityChanges;

  @override
  void onInit() {
    super.onInit();
    _activityChanges = _activities.changes.listen((changed) {
      if (changed.compareTo(fromKey) < 0 || changed.compareTo(todayKey) > 0) {
        unawaited(_loadBests());
        return;
      }
      unawaited(load());
    });
    unawaited(load());
  }

  @override
  void onClose() {
    unawaited(_activityChanges?.cancel());
    super.onClose();
  }

  /// Reads the list and, on its own, the bests.
  Future<void> load() {
    unawaited(_loadBests());
    return _loadList();
  }

  Future<void> _loadBests() async {
    final generation = ++_bestsGeneration;
    var served = const <PersonalBest>[];
    try {
      served = await _activities.fetchBests();
    } catch (_) {}
    if (generation == _bestsGeneration && !isClosed) bests.assignAll(served);
  }

  /// Reads the 30 days ending today, narrowed by the selected sport.
  Future<void> _loadList() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    final today = todayDayKey(now: _now());
    final from = shiftDayKey(today, -(windowDays - 1));
    try {
      final sport = filter.value.sport;
      final rows = await _activities.fetchRange(
        from,
        today,
        sport: sport,
        sportType: sport == null ? null : sportById(sport)?.strapType,
      );
      if (generation != _generation) return;
      final sorted = [...rows]
        ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
      activities.assignAll(sorted);
      status.value = LoadStatus.ready;
    } catch (_) {
      if (generation != _generation) return;
      status.value = LoadStatus.failed;
    }
  }

  /// Selects [next] and re-reads the range with its `sport` query.
  Future<void> selectFilter(AllWorkoutsFilter next) async {
    if (filter.value == next) return;
    filter.value = next;
    await _loadList();
  }

  /// The page state OpenPencil names, in the documented priority order.
  AllWorkoutsState get state {
    if (status.value == LoadStatus.loading) return AllWorkoutsState.loading;
    if (status.value == LoadStatus.failed) return AllWorkoutsState.error;
    if (_connectivity.offline.value && rows.isNotEmpty) {
      return AllWorkoutsState.offline;
    }
    if (rows.isEmpty) return AllWorkoutsState.empty;
    return filter.value == AllWorkoutsFilter.all
        ? AllWorkoutsState.list
        : AllWorkoutsState.filtered;
  }

  String get todayKey => todayDayKey(now: _now());

  String get fromKey => shiftDayKey(todayKey, -(windowDays - 1));

  /// The rows in the 30-day window that match the selected filter, newest
  /// first.
  List<ActivityMetric> get rows {
    final selected = filter.value;
    return [
      for (final activity in activities)
        if (_inWindow(activity) && _matches(activity, selected)) activity,
    ];
  }

  /// The visible rows grouped under their day, newest day first.
  List<AllWorkoutsDayGroup> get dayGroups {
    final order = <String>[];
    final byDay = <String, List<ActivityMetric>>{};
    for (final activity in rows) {
      byDay
          .putIfAbsent(activity.dayKey, () {
            order.add(activity.dayKey);
            return <ActivityMetric>[];
          })
          .add(activity);
    }
    return [
      for (final dayKey in order)
        AllWorkoutsDayGroup(dayKey: dayKey, rows: byDay[dayKey]!),
    ];
  }

  /// The sport the add sheet starts on: the newest visible row's sport, or
  /// Free training when the window has no row.
  String get addSportId {
    for (final row in rows) {
      final id = row.sportId ?? row.sport?.id;
      if (id != null && id.isNotEmpty) return id;
    }
    return 'free_training';
  }

  /// The hero's 30-day count of visible rows.
  int get count30 => rows.length;

  /// The ten recent-day dots, oldest first, today last. A day with a visible
  /// row is good; today with one is the haloed today dot.
  List<DotKind> get recentDots {
    final days = {
      for (final activity in rows)
        if (_inWindow(activity)) activity.dayKey,
    };
    final today = todayKey;
    final dots = <DotKind>[];
    for (var back = recentDayDots - 1; back >= 0; back--) {
      final has = days.contains(shiftDayKey(today, -back));
      if (back == 0) {
        dots.add(has ? DotKind.today : DotKind.empty);
      } else {
        dots.add(has ? DotKind.good : DotKind.empty);
      }
    }
    return dots;
  }

  bool _inWindow(ActivityMetric activity) {
    final from = fromKey;
    final to = todayKey;
    return activity.dayKey.compareTo(from) >= 0 &&
        activity.dayKey.compareTo(to) <= 0;
  }

  bool _matches(ActivityMetric activity, AllWorkoutsFilter selected) {
    if (selected == AllWorkoutsFilter.all) return true;
    final sport = activity.sport;
    if (sport != null && sport.id == selected.sport) return true;
    return activity.title.toLowerCase().contains(selected.matchWord);
  }
}
