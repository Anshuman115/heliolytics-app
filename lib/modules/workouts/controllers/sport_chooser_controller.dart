import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/haptics/app_haptics.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/workouts/sport_history_storage.dart';

/// How the chooser was opened: to start a workout, or to replace the sport of
/// one already running.
enum SportChooserMode { start, change }

/// One of the user's usual sports: the sport, its latest workout and how many
/// workouts of it the last 30 days hold.
class SportUsual {
  const SportUsual({
    required this.sport,
    required this.last,
    required this.count,
  });

  final Sport sport;
  final ActivityMetric last;
  final int count;
}

/// One recent sport chip. [title] is the workout's own name when it has one
/// that differs from the sport name.
class RecentSport {
  const RecentSport({required this.sport, required this.title});

  final Sport sport;
  final String title;
}

/// The Workouts sport chooser.
class SportChooserController extends GetxController {
  SportChooserController({
    required ActivitiesService activities,
    required SportHistoryStorage history,
    required AuthKeyStorage auth,
    required BandSessionService band,
    this.mode = SportChooserMode.start,
    this.currentSportId,
    this.currentDetail,
    DateTime Function()? now,
  }) : _activities = activities,
       _history = history,
       _auth = auth,
       _band = band,
       _now = now ?? DateTime.now;

  /// How the chooser was opened.
  final SportChooserMode mode;

  /// The sport being replaced, when the chooser was opened in change mode.
  final String? currentSportId;

  /// The goal line the change flow passes in, e.g. `5 km goal · outdoor`.
  final String? currentDetail;

  final ActivitiesService _activities;
  final SportHistoryStorage _history;
  final AuthKeyStorage _auth;
  final BandSessionService _band;
  final DateTime Function() _now;

  Worker? _bandWorker;

  final status = LoadStatus.loading.obs;

  /// True when the fetch failed and the saved copy is shown.
  final offline = false.obs;

  /// True when the phone has an auth key saved.
  final strapReady = false.obs;

  /// True while the strap link is up.
  final strapConnected = false.obs;

  final query = ''.obs;

  /// The family whose expanded frame is open, when one is.
  final expanded = Rxn<SportFamily>();

  final selected = Rxn<Sport>();

  final usual = <SportUsual>[].obs;

  final recent = <RecentSport>[].obs;

  @override
  void onInit() {
    super.onInit();
    strapConnected.value = _band.snapshot.value.isConnected;
    _bandWorker = ever(
      _band.snapshot,
      (snapshot) => strapConnected.value = snapshot.isConnected,
    );
    unawaited(load());
  }

  @override
  void onClose() {
    _bandWorker?.dispose();
    super.onClose();
  }

  /// Reads the last 30 days of activities, falling back to the saved copy
  /// when the fetch fails.
  Future<void> load() async {
    status.value = LoadStatus.loading;
    offline.value = false;
    strapReady.value = await _auth.read() != null;
    final today = _now();
    final toKey = dayKeyFor(today);
    final fromKey = dayKeyFor(
      DateTime(today.year, today.month, today.day - 29),
    );
    try {
      final rows = await _activities.fetchRange(fromKey, toKey);
      await _history.save(rows);
      _apply(rows);
      status.value = LoadStatus.ready;
    } catch (_) {
      final saved = await _history.read();
      if (saved == null || saved.isEmpty) {
        usual.clear();
        recent.clear();
        selected.value = null;
        status.value = LoadStatus.failed;
        return;
      }
      _apply(saved);
      offline.value = true;
      status.value = LoadStatus.ready;
    }
  }

  void _apply(List<ActivityMetric> rows) {
    final workouts = [
      for (final row in rows)
        if (row.kind == ActivityKind.workout && row.sport != null) row,
    ];
    usual.assignAll(_usual(workouts));
    recent.assignAll(_recent(workouts));
    selected.value = mode == SportChooserMode.start && usual.isNotEmpty
        ? usual.first.sport
        : null;
  }

  /// The sports with the most workouts, ties broken by the latest workout.
  List<SportUsual> _usual(List<ActivityMetric> workouts) {
    final counts = <String, int>{};
    final latest = <String, ActivityMetric>{};
    final sports = <String, Sport>{};
    for (final row in workouts) {
      final sport = row.sport!;
      sports[sport.id] = sport;
      counts[sport.id] = (counts[sport.id] ?? 0) + 1;
      final seen = latest[sport.id];
      if (seen == null || row.startedAt.isAfter(seen.startedAt)) {
        latest[sport.id] = row;
      }
    }
    final ids = sports.keys.toList()
      ..sort((a, b) {
        final byCount = counts[b]!.compareTo(counts[a]!);
        if (byCount != 0) return byCount;
        return latest[b]!.startedAt.compareTo(latest[a]!.startedAt);
      });
    return [
      for (final id in ids.take(3))
        SportUsual(sport: sports[id]!, last: latest[id]!, count: counts[id]!),
    ];
  }

  /// The distinct sports, newest first.
  List<RecentSport> _recent(List<ActivityMetric> workouts) {
    final ordered = [...workouts]
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    final seen = <String>{};
    final chips = <RecentSport>[];
    for (final row in ordered) {
      final sport = row.sport!;
      if (!seen.add(sport.id)) continue;
      final name = row.sportName;
      chips.add(
        RecentSport(
          sport: sport,
          title: name.isEmpty || name == sport.name ? sport.name : name,
        ),
      );
      if (chips.length == 3) break;
    }
    return chips;
  }

  /// True when the user has no workouts in the last 30 days.
  bool get isNewUser =>
      status.value == LoadStatus.ready && !offline.value && usual.isEmpty;

  /// The sports the first workout screen offers.
  List<Sport> get firstWorkoutSports => [
    sportById('run')!,
    sportById('walk')!,
    sportById('strength')!,
  ];

  /// The search matches for the current query.
  List<Sport> get results => searchSports(query.value);

  /// True when the query has text and no sport matches it.
  bool get noResults => query.value.trim().isNotEmpty && results.isEmpty;

  /// The sports of [family], in catalog order.
  List<Sport> familySports(SportFamily family) => sportsIn(family);

  /// How many sports [family] holds.
  int familyCount(SportFamily family) => sportsIn(family).length;

  /// The sport being replaced, in change mode.
  Sport? get currentSport {
    if (mode != SportChooserMode.change) return null;
    final id = currentSportId;
    return id == null ? null : sportById(id);
  }

  /// The sport a start begins with: the chosen one, or free training.
  Sport get startSport => selected.value ?? sportById('free_training')!;

  void setQuery(String value) => query.value = value;

  void clearQuery() => query.value = '';

  /// Opens [family], or closes it when it is already open.
  void toggleFamily(SportFamily family) {
    expanded.value = expanded.value == family ? null : family;
  }

  void select(Sport sport) {
    if (selected.value?.id != sport.id) AppHaptics.selection();
    selected.value = sport;
  }
}
