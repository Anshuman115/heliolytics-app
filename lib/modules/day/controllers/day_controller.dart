import 'dart:async';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/utils/hr_zones.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/edit_workout_request.dart';
import 'package:heliolytics/data/models/hr_sample.dart';
import 'package:heliolytics/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/data/models/workout_suggestion.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The Day states OpenPencil draws.
enum DayPageState {
  loading,
  error,
  needsProfile,
  noActivities,
  hrMissing,
  noTrend,
  loaded,
  pastDay,
}

/// The top bar's status caption: the sync state, or the strap battery on a
/// loaded today.
enum DayStatusKind { syncing, offline, saved, battery }

/// The load chip beside the hero caption. Owner decision 2026-12-10: `BIG DAY`
/// above 1.5 times the 30-day average, `STEADY` otherwise.
enum DayLoadChip { bigDay, steady }

/// One activity row, formatted the way the OpenPencil draws it.
class DayActivityRow {
  const DayActivityRow({
    required this.title,
    required this.kind,
    required this.timeText,
    required this.durationText,
    required this.sportType,
    this.id,
    this.sportId,
    this.suggestion,
  });

  final String title;
  final ActivityKind kind;
  final String timeText;
  final String durationText;
  final int sportType;
  final String? id;
  final String? sportId;

  /// The served suggestion whose opaque id is exactly this auto row's id.
  final WorkoutSuggestion? suggestion;
}

/// Day details › Day: training load, the day's signals, its activities and
/// the weekly load.
class DayController extends GetxController {
  DayController({
    required this.dayKey,
    required DailyMetricsService metrics,
    required ActivitiesService activities,
    required MetricSeriesService series,
    required ProfileService profile,
    required AuthKeyStorage auth,
    required NotesService notes,
    required SleepService sleep,
    required TrendsService trends,
    required SyncOrchestratorService sync,
    DateTime Function()? now,
  }) : _metrics = metrics,
       _activities = activities,
       _series = series,
       _profile = profile,
       _auth = auth,
       _notes = notes,
       _sleep = sleep,
       _trends = trends,
       _sync = sync,
       _now = now ?? DateTime.now;

  /// The ranges the weekly load card offers: W, M and 6M.
  static const List<TrendPeriod> periods = [
    TrendPeriod.week,
    TrendPeriod.month,
    TrendPeriod.sixMonths,
  ];

  static final DateFormat _dayTitle = DateFormat('EEE d MMM');
  static final DateFormat _rangeDay = DateFormat('d MMM');
  static final DateFormat _weekday = DateFormat('E');

  /// The day this page shows.
  final String dayKey;

  final DailyMetricsService _metrics;
  final ActivitiesService _activities;
  final MetricSeriesService _series;
  final ProfileService _profile;
  final AuthKeyStorage _auth;
  final NotesService _notes;
  final SleepService _sleep;
  final TrendsService _trends;
  final SyncOrchestratorService _sync;
  final DateTime Function() _now;

  StreamSubscription<String>? _sleepChanges;
  StreamSubscription<String>? _activityChanges;
  Worker? _syncEnded;
  int _periodRequest = 0;
  int _loadRequest = 0;
  int _refreshRequest = 0;
  List<HeartRateSample> _daySamples = const <HeartRateSample>[];

  /// The slot this row draws its handwritten line from.
  static const String noteSlot = 'day-details.day';

  final Rx<LoadStatus> status = LoadStatus.loading.obs;

  /// The selected day's daily metrics; null when the server has no row.
  final Rxn<DayMetric> day = Rxn<DayMetric>();

  /// The server's handwritten notes for the selected day; null while loading
  /// or when the notes request fails.
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// The 30 days before [dayKey], for the baseline average.
  final RxList<DayMetric> history = <DayMetric>[].obs;

  /// The day's activities, oldest first.
  final RxList<ActivityMetric> activities = <ActivityMetric>[].obs;

  /// The served suggestions on this day, keyed by their opaque id. The id is
  /// also the auto activity's id, so no time matching is inferred.
  final RxMap<String, WorkoutSuggestion> suggestionsById =
      <String, WorkoutSuggestion>{}.obs;

  final Rxn<UserProfile> profile = Rxn<UserProfile>();
  final RxnInt batteryPercent = RxnInt();
  final RxBool hrMissing = true.obs;
  final RxBool strainSheetOpen = false.obs;

  /// The load card's range. W reads the days already loaded; M and 6M read
  /// the Trends load frame ending on [dayKey].
  final Rx<TrendPeriod> period = TrendPeriod.week.obs;
  final Rx<LoadStatus> periodStatus = LoadStatus.ready.obs;
  final Rxn<MetricTrendSummary> periodTrend = Rxn<MetricTrendSummary>();

  HrZoneBreakdown _zones = computeHrZones(const <HeartRateSample>[]);

  @override
  void onInit() {
    super.onInit();
    _sleepChanges = _sleep.changes.listen((dayKey) {
      if (dayKey != this.dayKey) return;
      unawaited(load());
    });
    _activityChanges = _activities.changes.listen((dayKey) {
      if (dayKey != this.dayKey) return;
      unawaited(refreshActivities());
    });
    _syncEnded = ever<SyncRunSnapshot>(_sync.run, _onSyncRun);
    unawaited(load());
  }

  @override
  void onClose() {
    _syncEnded?.dispose();
    // A read that lands after the page closes writes nothing.
    _loadRequest++;
    _refreshRequest++;
    unawaited(_sleepChanges?.cancel());
    unawaited(_activityChanges?.cancel());
    super.onClose();
  }

  /// An accepted upload can have changed this day. A page already drawn is
  /// read again in place; any other starts its load over.
  void _onSyncRun(SyncRunSnapshot run) {
    if (run.outcome is! SyncAccepted) return;
    unawaited(status.value == LoadStatus.ready ? _reloadShown() : load());
  }

  /// Reads everything an upload can change while the page stays drawn. A
  /// failed read keeps what is shown.
  Future<void> _reloadShown() async {
    // Drops the note of the load this one replaces.
    final request = ++_loadRequest;
    final refresh = refreshActivities();
    final heartRate = _readPart(() => _series.fetchHeartRateForDay(dayKey));
    final battery = _readBattery();
    final notes = _readNotes();
    await refresh;
    final samples = await heartRate;
    final percent = await battery;
    final notesValue = await notes;
    if (request != _loadRequest) return;
    final served = samples.value;
    if (served == null) {
      AppLogger.instance.log(
        'Day heart rate reload failed',
        tag: 'day',
        error: samples.error,
      );
    } else {
      _applyHeartRate(served);
    }
    if (percent != null) batteryPercent.value = percent;
    if (notesValue != null) dayNotes.value = notesValue;
  }

  void _applyHeartRate(List<HeartRateSample> heartRate) {
    _daySamples = heartRate;
    _zones = computeHrZones(heartRate);
    hrMissing.value = heartRate.isEmpty;
  }

  /// Loads the day, its history, heart rate, activities, suggestions and
  /// phone state.
  Future<void> load() async {
    final request = ++_loadRequest;
    _refreshRequest++;
    final refreshAtStart = _refreshRequest;
    status.value = LoadStatus.loading;
    _periodRequest++;
    period.value = TrendPeriod.week;
    periodStatus.value = LoadStatus.ready;
    periodTrend.value = null;
    day.value = null;
    dayNotes.value = null;
    final notes = _readNotes();
    final suggestions = _readSuggestions();
    final suggestionsRequest = refreshAtStart;
    history.clear();
    activities.clear();
    suggestionsById.clear();
    hrMissing.value = true;
    _daySamples = const <HeartRateSample>[];
    _zones = computeHrZones(const <HeartRateSample>[]);
    try {
      final responses = await Future.wait<Object?>([
        _fetchDayHistory(),
        _series.fetchHeartRateForDay(dayKey),
        _activities.fetchDay(dayKey),
        _readProfile(),
        _readBattery(),
      ], eagerError: true);
      if (request != _loadRequest) return;
      final days = responses[0]! as List<DayMetric>;
      final heartRate = responses[1]! as List<HeartRateSample>;
      final activityList = responses[2]! as List<ActivityMetric>;
      profile.value = responses[3] as UserProfile?;
      batteryPercent.value = responses[4] as int?;

      // A refresh that started while this load was in flight owns the
      // activities, day and history; the older load must not replace them.
      if (refreshAtStart == _refreshRequest) {
        _applyDayAndHistory(days);
        activities.assignAll(
          [...activityList]..sort((a, b) => a.startedAt.compareTo(b.startedAt)),
        );
      }
      _applyHeartRate(heartRate);
      status.value = LoadStatus.ready;
    } catch (_) {
      if (request != _loadRequest) return;
      status.value = LoadStatus.failed;
    }
    final notesValue = await notes;
    if (request != _loadRequest) return;
    dayNotes.value = notesValue;
    final served = await suggestions;
    if (request != _loadRequest || suggestionsRequest != _refreshRequest) {
      return;
    }
    _applySuggestions(served);
  }

  /// Reads the day's activities, suggestions, metric and the history of the
  /// current load range again without reloading the rest of the page. A keep,
  /// dismiss, trim, delete or restore changes the day's load and calories, so
  /// the refresh keeps the selected range and replaces the visible values only
  /// after each read succeeds.
  Future<void> refreshActivities() async {
    final request = ++_refreshRequest;
    final currentPeriod = period.value;
    final periodRequest = _periodRequest;
    // Each read settles into a record at once, so a read that fails while an
    // earlier one is still awaited is never an unhandled error.
    final days = _readPart(_fetchDayHistory);
    final activitiesLoad = _readPart(() => _activities.fetchDay(dayKey));
    final trend = currentPeriod == TrendPeriod.week
        ? null
        : _readPart(() => _readTrend(currentPeriod));
    final suggestions = _tryReadSuggestions();
    final servedDays = await days;
    // A failed read keeps the last good day and history.
    if (servedDays.error == null && request == _refreshRequest) {
      _applyDayAndHistory(servedDays.value as List<DayMetric>);
    }
    final activityList = await activitiesLoad;
    // A failed read keeps the last good activities.
    if (activityList.error == null && request == _refreshRequest) {
      activities.assignAll(
        [...(activityList.value as List<ActivityMetric>)]
          ..sort((a, b) => a.startedAt.compareTo(b.startedAt)),
      );
    }
    final served = await suggestions;
    if (request == _refreshRequest && served != null) _applySuggestions(served);
    if (trend != null) {
      final summary = await trend;
      // A failed read keeps the last good range.
      if (summary.error == null &&
          request == _refreshRequest &&
          _periodRequest == periodRequest &&
          period.value == currentPeriod) {
        // A range selection still in flight holds older numbers.
        _periodRequest++;
        periodTrend.value = summary.value as MetricTrendSummary;
        periodStatus.value = LoadStatus.ready;
      }
    }
  }

  Future<({T? value, Object? error})> _readPart<T>(
    Future<T> Function() read,
  ) async {
    try {
      return (value: await read(), error: null);
    } catch (error) {
      return (value: null, error: error);
    }
  }

  /// The 31 days the day and its 30-day baseline read, from one request.
  Future<List<DayMetric>> _fetchDayHistory() =>
      _metrics.fetchRange(from: shiftDayKey(dayKey, -30), to: dayKey);

  /// Splits the served range into the selected day and the 30 days before it.
  void _applyDayAndHistory(List<DayMetric> days) {
    final byKey = <String, DayMetric>{
      for (final entry in days) entry.dayKey: entry,
    };
    day.value = byKey[dayKey];
    final previous = <DayMetric>[];
    for (var i = 1; i <= 30; i++) {
      final entry = byKey[shiftDayKey(dayKey, -i)];
      if (entry != null) previous.add(entry);
    }
    history.assignAll(previous);
  }

  /// The load trend for [next], the same read the range selector uses.
  Future<MetricTrendSummary> _readTrend(TrendPeriod next) =>
      _trends.loadTrend(dayKey: dayKey, period: next);

  /// The handwritten line for this row, or null when the server has none.
  String? get note => dayNotes.value?.text(noteSlot);

  /// The page state OpenPencil names, from the loaded data.
  DayPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return DayPageState.loading;
      case LoadStatus.failed:
        return DayPageState.error;
      case LoadStatus.ready:
        break;
    }
    if (needsProfile) return DayPageState.needsProfile;
    if (activities.isEmpty) return DayPageState.noActivities;
    if (hrMissing.value) return DayPageState.hrMissing;
    if (!hasTrend) return DayPageState.noTrend;
    return isToday ? DayPageState.loaded : DayPageState.pastDay;
  }

  /// Training load needs a birth date and sex in the profile; the load comes
  /// back null until both exist.
  bool get needsProfile {
    if (day.value?.trainingLoad != null) return false;
    final value = profile.value;
    return value == null || value.birthDate == null || value.sex == null;
  }

  bool get isToday => dayKey == todayDayKey(now: _now());

  /// The weekly trend needs at least two days with a load; one day alone
  /// shows "No trend data yet."
  bool get hasTrend => weeklyBars.where((load) => load != null).length >= 2;

  /// `Mon 30 Nov`.
  String get title {
    try {
      return _dayTitle.format(dayKeyToDate(dayKey));
    } on FormatException {
      return dayKey;
    }
  }

  /// The top bar's status caption: the sync state, or the strap battery on a
  /// loaded today. The copy itself belongs to the view.
  DayStatusKind get statusKind {
    switch (status.value) {
      case LoadStatus.loading:
        return DayStatusKind.syncing;
      case LoadStatus.failed:
        return DayStatusKind.offline;
      case LoadStatus.ready:
        break;
    }
    if (_profile.showingPhoneCopy.value) return DayStatusKind.offline;
    return isToday ? DayStatusKind.battery : DayStatusKind.saved;
  }

  /// The formatted load, or null when the day has no row.
  String? get loadText {
    final load = day.value?.trainingLoad;
    return load == null ? null : formatLoad(load);
  }

  /// The 30-day average OpenPencil shows beside the hero number.
  double? get baseline {
    var sum = 0.0;
    var count = 0;
    for (final entry in history) {
      final load = entry.trainingLoad;
      if (load != null) {
        sum += load;
        count++;
      }
    }
    return count == 0 ? null : sum / count;
  }

  /// The formatted 30-day average, or null when no history has a load.
  String? get baselineText => baseline == null ? null : formatLoad(baseline);

  /// The hero caption's chip; null without a load or an average.
  DayLoadChip? get loadChip {
    final load = day.value?.trainingLoad;
    final average = baseline;
    if (load == null || average == null) return null;
    return load > average * 1.5 ? DayLoadChip.bigDay : DayLoadChip.steady;
  }

  /// The hero's 30 bars, oldest first, ending on [dayKey].
  List<double?> get comparisonBars => [
    for (var i = 29; i >= 0; i--) _loadOn(shiftDayKey(dayKey, -i)),
  ];

  /// The weekly chart's 7 bars, oldest first, ending on [dayKey].
  List<double?> get weeklyBars => [
    for (var i = 6; i >= 0; i--) _loadOn(shiftDayKey(dayKey, -i)),
  ];

  /// Switches the load card's range. M and 6M read their load frame; a
  /// failed read can be retried by selecting the range again. A reply for a
  /// range the user has left is dropped.
  Future<void> selectPeriod(TrendPeriod next) async {
    if (period.value == next && periodStatus.value != LoadStatus.failed) return;
    final request = ++_periodRequest;
    period.value = next;
    periodTrend.value = null;
    if (next == TrendPeriod.week) {
      periodStatus.value = LoadStatus.ready;
      return;
    }
    periodStatus.value = LoadStatus.loading;
    try {
      final summary = await _readTrend(next);
      if (request != _periodRequest) return;
      periodTrend.value = summary;
      periodStatus.value = LoadStatus.ready;
    } catch (_) {
      if (request != _periodRequest) return;
      periodStatus.value = LoadStatus.failed;
    }
  }

  /// The bars of the selected range, oldest first: seven days for W, thirty
  /// days for M and twelve fifteen-day averages for 6M.
  List<double?> get periodBars => period.value == TrendPeriod.week
      ? weeklyBars
      : [
          for (final point in periodTrend.value?.points ?? const <TrendPoint>[])
            point.value,
        ];

  /// Whether the loaded M or 6M range has at least two days with a load.
  bool get periodHasTrend =>
      (periodTrend.value?.dailyValues.whereType<double>().length ?? 0) >= 2;

  /// The first and last day the M or 6M bars cover, as `3 Nov`; null until
  /// the range is read.
  ({String from, String to})? get periodRange {
    final points = periodTrend.value?.points;
    if (points == null || points.isEmpty) return null;
    return (
      from: _rangeDay.format(dayKeyToDate(points.first.fromDayKey)),
      to: _rangeDay.format(dayKeyToDate(points.last.toDayKey)),
    );
  }

  /// The day the comparison bars end on, as "23 Dec".
  String get barsEndText => _rangeDay.format(dayKeyToDate(dayKey));

  /// The first letter of each weekly bar's weekday, oldest first.
  List<String> get weeklyDayInitials => [
    for (var i = 6; i >= 0; i--)
      _weekday.format(dayKeyToDate(shiftDayKey(dayKey, -i))).substring(0, 1),
  ];

  String get zonesLowText => _zoneText(_zoneSeconds(1, 3));

  String get zonesHighText => _zoneText(_zoneSeconds(4, 5));

  String? get stepsText {
    final steps = day.value?.steps;
    return steps == null ? null : formatStepCount(steps);
  }

  String? get kcalText {
    final kcal = day.value?.dayCaloriesKcal;
    return kcal == null ? null : formatStepCount(kcal);
  }

  List<DayActivityRow> get activityRows => [
    for (final activity in activities)
      DayActivityRow(
        title: activity.title,
        kind: activity.kind,
        timeText: formatWallClock(
          istWallClock(activity.startedAt),
          padHour: false,
        ),
        durationText: formatClockDuration(activity.durationSec),
        sportType: activity.sportType,
        id: activity.id,
        sportId: activity.sportId,
        suggestion: activity.isAuto && activity.id != null
            ? suggestionsById[activity.id]
            : null,
      ),
  ];

  void openStrainSheet() => strainSheetOpen.value = true;

  /// Opens the summary of the workout at [index].
  void openActivityAt(int index) {
    if (index < 0 || index >= activities.length) return;
    final id = activities[index].id;
    if (id != null) Get.toNamed<void>(Routes.workoutSummary(id));
  }

  /// Opens the suggested editor for [row], carrying the day's already-read
  /// heart rate so the editor does not read it again.
  void reviewSuggestion(DayActivityRow row) {
    final suggestion = row.suggestion;
    if (suggestion == null) return;
    Get.toNamed<void>(
      Routes.editWorkout,
      arguments: EditWorkoutRequest.suggested(
        suggestion: suggestion,
        dayKey: dayKey,
        samples: _daySamples,
      ),
    );
  }

  void closeStrainSheet() => strainSheetOpen.value = false;

  double? _loadOn(String key) {
    if (key == dayKey) return day.value?.trainingLoad;
    for (final entry in history) {
      if (entry.dayKey == key) return entry.trainingLoad;
    }
    return null;
  }

  int _zoneSeconds(int first, int last) => _zones.zones
      .where((zone) => zone.index >= first && zone.index <= last)
      .fold(0, (total, zone) => total + zone.seconds);

  /// `1h 24m`, `1h 06m`, `18m`, or `0:00` when no time was recorded.
  static String _zoneText(int seconds) {
    if (seconds <= 0) return '0:00';
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    return hours > 0
        ? '${hours}h ${minutes.toString().padLeft(2, '0')}m'
        : '${minutes}m';
  }

  /// The served suggestions whose start falls on this IST day; a failed read
  /// shows none rather than inventing one.
  Future<List<WorkoutSuggestion>> _readSuggestions() async =>
      await _tryReadSuggestions() ?? const <WorkoutSuggestion>[];

  /// The served suggestions, or null when the read failed; a refresh keeps the
  /// last good rows instead of clearing them on a failed read.
  Future<List<WorkoutSuggestion>?> _tryReadSuggestions() async {
    try {
      return await _activities.fetchSuggestions();
    } catch (error) {
      AppLogger.instance.log(
        'Day suggestions failed',
        tag: 'day',
        error: error,
      );
      return null;
    }
  }

  void _applySuggestions(List<WorkoutSuggestion> served) {
    final byId = <String, WorkoutSuggestion>{};
    for (final suggestion in served) {
      if (dayKeyFor(istWallClock(suggestion.start)) != dayKey) continue;
      byId[suggestion.id] = suggestion;
    }
    suggestionsById.assignAll(byId);
  }

  /// The notes for [dayKey]; a failed request logs and leaves the row blank
  /// without failing the page.
  Future<DayNotes?> _readNotes() async {
    try {
      return await _notes.fetchDay(dayKey);
    } catch (error) {
      AppLogger.instance.log('Day notes failed', tag: 'day', error: error);
      return null;
    }
  }

  Future<UserProfile?> _readProfile() async {
    try {
      return (await _profile.fetchProfile()).profile;
    } catch (_) {
      return null;
    }
  }

  Future<int?> _readBattery() async {
    try {
      return await _auth.readBattery();
    } catch (_) {
      return null;
    }
  }
}
