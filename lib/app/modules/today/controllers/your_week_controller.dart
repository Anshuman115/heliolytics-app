import 'dart:async';

import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/week_summary.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/steps_service.dart';
import 'package:heliolytics/app/data/services/health/week_summary_service.dart';

/// The Your week states OpenPencil draws (`today/your-week`).
enum YourWeekState {
  loading,
  failedToLoad,

  /// The week story page.
  weekStoryPage,

  /// The day by day page.
  dayByDayPage,

  /// Four or fewer days recorded, checked before the comparisons.
  onlyFourDaysRecorded,

  /// Five or more days recorded and steps at most 0.80 times last week's.
  roughWeek,

  /// Five or more days recorded; also the card drawn for a flat week.
  sevenDaysUpOnLastWeek,
}

/// The screen the module shows: the Today card, the week story or the day by
/// day list.
enum YourWeekPage { todayWeek, weekStory, dayByDay }

/// Today › Your week: the week's seven rings, the story page and the day by
/// day page.
///
/// The state priority is: loading, failed to load, the week story page, the
/// day by day page, too few days (checked before the comparison), rough week
/// (at most 0.80 times last week's steps), seven days up on last week (the
/// drawn card, also for a flat week). A reply from the phone's saved copy is
/// [offlineSaved], not a state.
class YourWeekController extends GetxController {
  YourWeekController({
    required WeekSummaryService week,
    required DailyMetricsService metrics,
    required StepsService steps,
    required ActivitiesService activities,
    required NotesService notes,
    required ConnectivityState connectivity,
    String? dayKey,
    DateTime Function()? now,
    Future<ShareResult> Function(ShareParams params)? share,
  }) : _week = week,
       _metrics = metrics,
       _steps = steps,
       _activities = activities,
       _notes = notes,
       _connectivity = connectivity,
       _now = now ?? DateTime.now,
       _share = share ?? SharePlus.instance.share {
    _dayKey = (dayKey ?? todayDayKey(now: _now())).obs;
  }

  /// The hand note slot the row carries; all its states share it.
  static const String noteSlot = 'today.your-week';

  /// The hand note slot the week story page carries.
  static const String storyNoteSlot = 'today.your-week.week-story-page';

  /// The days a week has.
  static const int weekDays = 7;

  /// Four or fewer recorded days cannot be compared with last week.
  static const int tooFewDays = 4;

  /// This week's steps at most this many times last week's count as rough.
  static const double roughRatio = 0.80;

  /// One dot on the story page per this many steps.
  static const int stepsPerDot = 2000;

  /// The dots a day column draws.
  static const int maxDots = 7;

  final WeekSummaryService _week;
  final DailyMetricsService _metrics;
  final StepsService _steps;
  final ActivitiesService _activities;
  final NotesService _notes;
  final ConnectivityState _connectivity;
  final DateTime Function() _now;
  final Future<ShareResult> Function(ShareParams params) _share;

  late final RxString _dayKey;
  int _generation = 0;

  /// The day whose week the screen draws.
  String get dayKey => _dayKey.value;

  /// The local today, for the day by day page's last row.
  String get todayKey => todayDayKey(now: _now());

  /// Monday of the selected day's week.
  String get weekStart => weekStartFor(_dayKey.value);

  /// Sunday of the selected day's week.
  String get weekEnd => shiftDayKey(weekStart, weekDays - 1);

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<WeekSummary> week = Rxn<WeekSummary>();

  /// The week that last loaded, kept for the failed page's saved week card.
  final Rxn<WeekSummary> savedWeek = Rxn<WeekSummary>();

  /// The selected week plus the day after it, so every night has its morning.
  final RxList<DayMetric> dayMetrics = <DayMetric>[].obs;

  /// The minutes asleep after each day, keyed by that day.
  final RxMap<String, int> asleepMinsByDay = <String, int>{}.obs;

  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// The step goal the rings compare each day against, from `GET /api/steps`.
  final RxnInt stepGoal = RxnInt();

  /// The first workout's sport name for each day of the week.
  final RxMap<String, String> sportByDay = <String, String>{}.obs;

  /// The screen drawn: the Today card, the week story or the day by day list.
  final Rx<YourWeekPage> page = YourWeekPage.todayWeek.obs;

  /// True when the last share could not open the share sheet; the next share
  /// or a week load clears it.
  final RxBool shareFailed = false.obs;
  bool _sharing = false;

  /// Whether there is a loaded week with a recorded day to share. Loading, a
  /// failed load, a week with nothing recorded and the day by day page have
  /// nothing to share.
  bool get canShare =>
      status.value == LoadStatus.ready &&
      page.value != YourWeekPage.dayByDay &&
      week.value != null &&
      recordedDays > 0;

  /// True when the latest week reply came from the phone's saved copy.
  bool get offline => _connectivity.offline.value;

  /// True when the phone served the saved copy instead of the server.
  bool get offlineSaved => offline;

  /// When the phone saved the copy it served, or null on a network reply.
  DateTime? get savedCopyAt => _connectivity.savedCopyAt.value;

  /// The Monday that starts [dayKey]'s week; the week-summary route requires
  /// a Monday whatever week-start preference the screen displays.
  static String weekStartFor(String dayKey) =>
      weekStartKey(dayKey, startWeekday: DateTime.monday);

  /// The week's days, oldest first.
  List<WeekSummaryDay> get days => week.value?.days ?? const [];

  int get recordedDays => week.value == null ? 0 : recordedDaysOf(week.value!);

  int get goalDays => week.value == null ? 0 : goalDaysOf(week.value!);

  /// The days of a week that have a reading behind them.
  static int recordedDaysOf(WeekSummary summary) =>
      summary.days.where((day) => day.recorded).length;

  /// The days of a week that reached their goal.
  static int goalDaysOf(WeekSummary summary) =>
      summary.days.where((day) => day.goalMet ?? false).length;

  int get weekSteps => days.fold(0, (sum, day) => sum + (day.steps ?? 0));

  int? get lastWeekSteps => week.value?.lastWeek?.steps;

  /// This week's steps a day over last week's; null without last week's total.
  double? get stepsRatio {
    final shown = week.value;
    return shown == null ? null : ratioOf(shown, asOf: todayKey);
  }

  /// The signed percent change against last week, for the row's right side.
  int? get stepsChangePct {
    final shown = week.value;
    return shown == null ? null : changePctOf(shown, asOf: todayKey);
  }

  /// The days of [summary] up to and including [asOf]: a week still running
  /// has fewer than seven, a finished one has all seven.
  static int elapsedDaysOf(WeekSummary summary, {required String asOf}) =>
      summary.days.where((day) => day.dayKey.compareTo(asOf) <= 0).length;

  /// The week's steps a day over last week's steps a day; null without last
  /// week's total. A week still running is averaged over its elapsed days, so
  /// it is not set against a whole week's total.
  static double? ratioOf(WeekSummary summary, {required String asOf}) {
    final last = summary.lastWeek?.steps;
    if (last == null || last <= 0) return null;
    final elapsed = elapsedDaysOf(summary, asOf: asOf);
    if (elapsed == 0) return null;
    final steps = summary.days
        .where((day) => day.dayKey.compareTo(asOf) <= 0)
        .fold(0, (sum, day) => sum + (day.steps ?? 0));
    return (steps / elapsed) / (last / weekDays);
  }

  /// The signed percent change of a week against the one before it.
  static int? changePctOf(WeekSummary summary, {required String asOf}) {
    final ratio = ratioOf(summary, asOf: asOf);
    return ratio == null ? null : ((ratio - 1) * 100).round();
  }

  /// The state a loaded week draws: too few days, a rough week, or the up card.
  static YourWeekState stateOf(WeekSummary summary, {required String asOf}) {
    if (recordedDaysOf(summary) <= tooFewDays) {
      return YourWeekState.onlyFourDaysRecorded;
    }
    final ratio = ratioOf(summary, asOf: asOf);
    if (ratio != null && ratio <= roughRatio) return YourWeekState.roughWeek;
    return YourWeekState.sevenDaysUpOnLastWeek;
  }

  /// The steps an average recorded day had.
  int? get stepsPerDay {
    final recorded = recordedDays;
    if (recorded == 0) return null;
    return (weekSteps / recorded).round();
  }

  int get activeMinTotal =>
      days.fold(0, (sum, day) => sum + (day.activeMin ?? 0));

  int get workoutsTotal =>
      days.fold(0, (sum, day) => sum + (day.workouts ?? 0));

  int? get lastWeekWorkouts => week.value?.lastWeek?.workouts;

  /// Workouts this week minus last week's pace over the same number of days;
  /// null without last week's total. A running week is not set against a
  /// whole week's count.
  int? get workoutsDelta {
    final last = lastWeekWorkouts;
    final shown = week.value;
    if (last == null || shown == null) return null;
    final elapsed = elapsedDaysOf(shown, asOf: todayKey);
    return (workoutsTotal - last * elapsed / weekDays).round();
  }

  /// The day with the most steps, a day key.
  String? get busiestDay => week.value?.busiestDay;

  /// The dots a day column draws: one per 2,000 steps, rounded, seven at most.
  static int dotsFor(int? steps) {
    if (steps == null || steps <= 0) return 0;
    final dots = (steps / stepsPerDot).round();
    return dots > maxDots ? maxDots : dots;
  }

  /// The story page's dot columns, one list per day, oldest first.
  List<int> get stepDots => [for (final day in days) dotsFor(day.steps)];

  /// The minutes asleep after each of [days], keyed by that day.
  ///
  /// Sleep is keyed by the morning it ended, so the night after a day is the
  /// `sleepMins` of the day after it.
  static Map<String, int> asleepByDay(
    List<WeekSummaryDay> days,
    List<DayMetric> metrics,
  ) {
    final sleep = <String, int>{};
    for (final metric in metrics) {
      final mins = metric.sleepMins;
      if (mins != null) sleep[metric.dayKey] = mins;
    }
    final out = <String, int>{};
    for (final day in days) {
      final mins = sleep[shiftDayKey(day.dayKey, 1)];
      if (mins != null) out[day.dayKey] = mins;
    }
    return out;
  }

  /// The minutes asleep after [dayKey], or null when the night has none.
  int? asleepMins(String dayKey) => asleepMinsByDay[dayKey];

  /// The nights the week has, averaged; null when none was recorded.
  int? get avgAsleepMins {
    final values = asleepMinsByDay.values;
    if (values.isEmpty) return null;
    return (values.reduce((a, b) => a + b) / values.length).round();
  }

  /// True for today's row before its night has ended, which OpenPencil draws as
  /// Tonight.
  bool isTonight(String dayKey) =>
      dayKey == todayKey && asleepMins(dayKey) == null;

  /// The steps an average day of the saved week had, for the failed page.
  int? get savedWeekStepsPerDay {
    final saved = savedWeek.value;
    if (saved == null) return null;
    final recorded = saved.days.where((day) => day.recorded).length;
    if (recorded == 0) return null;
    final steps = saved.days.fold(0, (sum, day) => sum + (day.steps ?? 0));
    return (steps / recorded).round();
  }

  /// The server's hand note for the row, or null when it has none.
  String? get note => dayNotes.value?.text(noteSlot);

  /// The server's hand note for the week story page, or null when it has
  /// none.
  String? get storyNote => dayNotes.value?.text(storyNoteSlot);

  /// The sport the day's first workout was, for the day by day list.
  String? sportFor(String dayKey) => sportByDay[dayKey];

  /// True when the drawn week is the week today falls in; the week picker's
  /// forward arrow stops here.
  bool get isThisWeek => weekStart == weekStartFor(todayKey);

  /// The state OpenPencil names, strongest first.
  YourWeekState get state {
    switch (status.value) {
      case LoadStatus.loading:
        return YourWeekState.loading;
      case LoadStatus.failed:
        return YourWeekState.failedToLoad;
      case LoadStatus.ready:
        break;
    }
    switch (page.value) {
      case YourWeekPage.weekStory:
        return YourWeekState.weekStoryPage;
      case YourWeekPage.dayByDay:
        return YourWeekState.dayByDayPage;
      case YourWeekPage.todayWeek:
        break;
    }
    final shown = week.value;
    if (shown == null) return YourWeekState.failedToLoad;
    return stateOf(shown, asOf: todayKey);
  }

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the week, its nights and its hand note.
  Future<void> load() async {
    final generation = ++_generation;
    final start = weekStart;
    status.value = LoadStatus.loading;
    shareFailed.value = false;
    final side = Future.wait([
      _readNotes(_dayKey.value, generation),
      _readMetrics(start, generation),
      _readSteps(_dayKey.value, generation),
      _readActivities(start, generation),
    ]);
    try {
      final summary = await _week.fetchWeek(start);
      if (generation != _generation) return;
      week.value = summary;
      savedWeek.value = summary;
      status.value = LoadStatus.ready;
    } on ApiException catch (error) {
      if (generation != _generation) return;
      status.value = LoadStatus.failed;
      AppLogger.instance.log(
        'Today your week failed',
        tag: 'today',
        error: error,
      );
    } catch (error) {
      if (generation != _generation) return;
      status.value = LoadStatus.failed;
      AppLogger.instance.log(
        'Today your week failed',
        tag: 'today',
        error: error,
      );
    }
    await side;
    if (generation != _generation) return;
    asleepMinsByDay.assignAll(asleepByDay(days, dayMetrics));
  }

  /// Draws the week of [dayKey] instead, dropping a reply still in flight for
  /// the old week.
  Future<void> selectDay(String dayKey) async {
    if (dayKey == _dayKey.value && status.value == LoadStatus.ready) return;
    _dayKey.value = dayKey;
    week.value = null;
    dayMetrics.clear();
    asleepMinsByDay.clear();
    dayNotes.value = null;
    stepGoal.value = null;
    sportByDay.clear();
    page.value = YourWeekPage.todayWeek;
    await load();
  }

  Future<void> retry() => load();

  /// Opens the share sheet with [text], which the view builds from the numbers
  /// it draws. Returns false when there is nothing to share, a share is
  /// already open, the sheet could not open ([shareFailed] is then set) or the
  /// user closed it without sharing.
  Future<bool> shareWeek(String text, {String? subject}) async {
    if (!canShare || _sharing) return false;
    _sharing = true;
    shareFailed.value = false;
    try {
      final shared = await _share(ShareParams(text: text, subject: subject));
      return shared.status != ShareResultStatus.dismissed;
    } catch (error) {
      AppLogger.instance.log(
        'Today your week share failed',
        tag: 'today',
        error: error,
      );
      shareFailed.value = true;
      return false;
    } finally {
      _sharing = false;
    }
  }

  /// Opens the week story page over the card.
  void openStory() => page.value = YourWeekPage.weekStory;

  /// Opens the day by day page, reached from the story page.
  void openDayByDay() => page.value = YourWeekPage.dayByDay;

  /// Leaves the day by day page for the story page, or the story page for the
  /// card.
  void back() {
    page.value = page.value == YourWeekPage.dayByDay
        ? YourWeekPage.weekStory
        : YourWeekPage.todayWeek;
  }

  Future<void> _readMetrics(String weekStart, int generation) async {
    final List<DayMetric> metrics;
    try {
      metrics = await _metrics.fetchRange(
        from: weekStart,
        to: shiftDayKey(weekStart, weekDays),
      );
    } catch (error) {
      if (generation != _generation) return;
      dayMetrics.clear();
      AppLogger.instance.log(
        'Today your week nights failed',
        tag: 'today',
        error: error,
      );
      return;
    }
    if (generation != _generation) return;
    dayMetrics.assignAll(metrics);
  }

  Future<void> _readNotes(String dayKey, int generation) async {
    try {
      final reply = await _notes.fetchDay(dayKey);
      if (generation != _generation) return;
      dayNotes.value = reply;
    } catch (error) {
      AppLogger.instance.log(
        'Today your week note failed',
        tag: 'today',
        error: error,
      );
    }
  }

  Future<void> _readSteps(String dayKey, int generation) async {
    try {
      final day = await _steps.fetchDay(dayKey);
      if (generation != _generation) return;
      stepGoal.value = day.goal;
    } catch (error) {
      if (generation != _generation) return;
      stepGoal.value = null;
      AppLogger.instance.log(
        'Today your week goal failed',
        tag: 'today',
        error: error,
      );
    }
  }

  Future<void> _readActivities(String weekStart, int generation) async {
    final List<ActivityMetric> activities;
    try {
      activities = await _activities.fetchRange(
        weekStart,
        shiftDayKey(weekStart, weekDays - 1),
      );
    } catch (error) {
      if (generation != _generation) return;
      sportByDay.clear();
      AppLogger.instance.log(
        'Today your week sports failed',
        tag: 'today',
        error: error,
      );
      return;
    }
    if (generation != _generation) return;
    final workouts =
        activities
            .where((activity) => activity.kind == ActivityKind.workout)
            .toList()
          ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    final first = <String, String>{};
    for (final workout in workouts) {
      first.putIfAbsent(workout.dayKey, () => workout.sportName);
    }
    sportByDay.assignAll(first);
  }
}
