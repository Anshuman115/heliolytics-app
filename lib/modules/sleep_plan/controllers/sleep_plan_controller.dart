import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/age.dart';
import 'package:heliolytics/core/utils/sleep_week_nights.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/sleep_plan.dart';
import 'package:heliolytics/data/models/user_profile_details.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/goals_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/storage/wake_buzz_storage.dart';
import 'package:heliolytics/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/data/services/strap/alarms/strap_alarm_service.dart';

/// The sleep plan states OpenPencil draws, in priority order.
enum SleepPlanPageState {
  loading,

  /// No plan and no saved copy. OpenPencil draws no frame for it.
  failed,

  /// The plan came from the phone's saved copy, so edits wait.
  offline,

  /// The sleep need sheet is open over the page.
  editNeed,

  /// The wake time sheet is open over the page.
  editWake,

  /// A save just landed.
  saved,

  /// No wake time set yet.
  notSet,

  /// The plan is still learning the need from the nights worn.
  learning,

  /// A plan with a lights-out time.
  set,
}

/// Which wake time the edit sheet's wheels change.
enum WakeTarget { weekdays, weekend, everyDay }

/// Sleep › Sleep plan: the plan, its wake times and need, the learning
/// progress and the week's plan results.
///
/// The page state priority is: loading, failed, offline (before the sheets
/// because the offline frame blocks edits), edit need, edit wake, saved (the
/// transient report of a save), not set, learning, set.
class SleepPlanController extends GetxController {
  SleepPlanController({
    required SleepService sleep,
    required ProfileService profile,
    required GoalsService goals,
    required DailyMetricsService daily,
    required NotesService notes,
    required ConnectivityState connectivity,
    required WindDownReminderStorage reminder,
    required StrapAlarmService alarms,
    required WakeBuzzStorage wakeBuzz,
    String Function()? today,
  }) : _sleep = sleep,
       _profile = profile,
       _goals = goals,
       _daily = daily,
       _notes = notes,
       _connectivity = connectivity,
       _reminder = reminder,
       _alarms = alarms,
       _wakeBuzz = wakeBuzz,
       _today = today ?? todayDayKey;

  /// The row's hand note slot.
  static const String noteSlot = 'sleep.sleep-plan';

  /// The nights the page's week dots draw.
  static const int weekNightsWindow = 7;

  /// The wake time the sheet shows and saves when the plan has none stored.
  static const String defaultWake = '07:00';

  /// The days mask a first plan saves: every night, since the server gives
  /// no lights out time for a night the mask leaves off, and no screen edits
  /// the mask yet.
  static const String defaultDaysMask = '1111111';

  /// The days the learning card's dot grid draws, three rows of ten.
  static const int learningWindowDays = 30;

  /// The sleep needs the need sheet offers, 7h, 8h and 9h.
  static const List<int> needOptionsMin = [420, 480, 540];

  final SleepService _sleep;
  final ProfileService _profile;
  final GoalsService _goals;
  final DailyMetricsService _daily;
  final NotesService _notes;
  final ConnectivityState _connectivity;
  final WindDownReminderStorage _reminder;
  final StrapAlarmService _alarms;
  final WakeBuzzStorage _wakeBuzz;
  final String Function() _today;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<SleepPlan> plan = Rxn<SleepPlan>();
  final Rxn<UserProfileDetails> profile = Rxn<UserProfileDetails>();

  /// The saved sleep goal. The server names the target only once a plan is
  /// stored, so the first plan is previewed with this.
  final RxnInt goalMin = RxnInt();

  /// The 30 days of daily metrics ending today; empty when the read failed.
  final RxList<DayMetric> history = RxList<DayMetric>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  final RxBool editWakeOpen = false.obs;
  final RxBool editNeedOpen = false.obs;

  /// The wake target the sheet's tiles select.
  final Rx<WakeTarget> wakeTarget = WakeTarget.weekdays.obs;

  /// The wheel's value while the wake sheet is open.
  final RxString draftWake = ''.obs;

  /// The nights the plan runs, Monday first, while the wake sheet is open.
  final RxString draftDaysMask = ''.obs;

  /// The need while the need sheet is open; null means the age default.
  final RxnInt draftNeedMin = RxnInt();

  final RxBool saving = false.obs;
  final RxBool saveFailed = false.obs;
  final Rxn<ApiException> saveError = Rxn<ApiException>();

  /// True after a save landed, until the next edit.
  final RxBool saved = false.obs;

  /// The goal the Sleep goal sheet saved, for the page's toast until the
  /// next edit.
  final RxnInt goalSavedMin = RxnInt();

  /// The wake buzz alarm's switch as the strap last reported it; null until
  /// the alarms have been read.
  bool? get wakeAlarmOn => _wakeBuzz.pick(_alarms.list.value)?.enabled;

  Future<SleepPlan> Function()? _retryWrite;
  void Function()? _retryClose;

  String _weekdayDraft = '';
  String _weekendDraft = '';
  int _loadGeneration = 0;

  /// Counts the reads and writes of the plan so an older reply cannot
  /// replace a newer plan.
  int _planVersion = 0;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reports the goal the Sleep goal sheet saved and reads the plan again, so
  /// the page shows the new target. The toast stays until the next edit.
  Future<void> onGoalSaved(int minutes) async {
    goalSavedMin.value = minutes;
    saved.value = false;
    saveFailed.value = false;
    saveError.value = null;
    await load();
  }

  /// Reads the plan, the profile, the 30 days of sleep scores and the note.
  ///
  /// Only the plan read decides the page state; the profile and the daily
  /// metrics fill their own parts and log a failure without failing the page.
  /// A newer read keeps the page, so an older reply cannot replace it.
  Future<void> load() async {
    final generation = ++_loadGeneration;
    final version = ++_planVersion;
    status.value = LoadStatus.loading;
    final notesFuture = _readNotes(generation);
    final profileFuture = _readProfile(generation);
    final goalFuture = _readGoal(generation);
    final historyFuture = _readHistory(generation);
    final alarmFuture = _readAlarms();
    try {
      final fresh = await _sleep.fetchPlan();
      if (generation != _loadGeneration) return;
      if (version == _planVersion) plan.value = fresh;
      status.value = LoadStatus.ready;
    } on ApiException {
      if (generation != _loadGeneration) return;
      status.value = LoadStatus.failed;
    } catch (error) {
      if (generation != _loadGeneration) return;
      AppLogger.instance.log(
        'Sleep plan failed',
        tag: 'sleep_plan',
        error: error,
      );
      status.value = LoadStatus.failed;
    }
    await Future.wait([
      notesFuture,
      profileFuture,
      goalFuture,
      historyFuture,
      alarmFuture,
    ]);
  }

  /// Reads the plan again without leaving the page, for a plan another screen
  /// may have changed, such as the lead the Wind-down page saves. A save or a
  /// newer read in flight wins over this reply, and a failure keeps the plan
  /// shown.
  Future<void> refreshPlan() async {
    if (status.value != LoadStatus.ready || saving.value) return;
    final version = ++_planVersion;
    try {
      final fresh = await _sleep.fetchPlan();
      if (version != _planVersion) return;
      plan.value = fresh;
    } catch (error) {
      AppLogger.instance.log(
        'Sleep plan refresh failed',
        tag: 'sleep_plan',
        error: error,
      );
    }
  }

  /// The page state OpenPencil names.
  SleepPlanPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return SleepPlanPageState.loading;
      case LoadStatus.failed:
        return SleepPlanPageState.failed;
      case LoadStatus.ready:
        break;
    }
    if (offline) return SleepPlanPageState.offline;
    if (editNeedOpen.value) return SleepPlanPageState.editNeed;
    if (editWakeOpen.value) return SleepPlanPageState.editWake;
    if (saved.value) return SleepPlanPageState.saved;
    if (!(plan.value?.isSet ?? false)) return SleepPlanPageState.notSet;
    if (learning) return SleepPlanPageState.learning;
    return SleepPlanPageState.set;
  }

  /// The phone is showing a saved copy of the plan, so edits wait.
  bool get offline => _connectivity.offline.value;

  bool get canSave =>
      status.value == LoadStatus.ready && !saving.value && !offline;

  /// The stored plan's lights out time.
  String? get bedtime => plan.value?.bedtime;

  /// The lights out time the wake sheet shows for the wake on its wheel: that
  /// wake minus [targetMin], on the 24-hour clock, as the server counts the
  /// stored [bedtime]. Null while the target or the wheel's time is unknown.
  String? get draftBedtime {
    final target = targetMin;
    final draft = draftWake.value;
    final parts = (draft.isEmpty ? defaultWake : draft).split(':');
    final hour = parts.length == 2 ? int.tryParse(parts[0]) : null;
    final minute = parts.length == 2 ? int.tryParse(parts[1]) : null;
    if (target == null || hour == null || minute == null) return null;
    final bed = (hour * 60 + minute - target) % (24 * 60);
    return '${(bed ~/ 60).toString().padLeft(2, '0')}:'
        '${(bed % 60).toString().padLeft(2, '0')}';
  }

  /// The clock time the wind down starts, lights out minus the plan lead.
  String? get windDownTime => plan.value?.windDownTime;

  /// Whether the wind-down reminder switch is on.
  bool get windDownOn => _reminder.enabled.value;

  /// The need the plan uses: its own copy, else the profile's.
  int? get needMin => plan.value?.sleepNeedMin ?? profile.value?.sleepNeedMin;

  /// The target the plan uses for bedtime: the goal once set, else the need.
  int? get targetMin => plan.value?.targetMin ?? goalMin.value ?? needMin;

  /// Which target [targetMin] is: the goal or the need.
  SleepTargetSource? get targetSource =>
      plan.value?.targetSource ??
      (goalMin.value == null ? null : SleepTargetSource.goal);

  /// Where the profile says the need came from, such as `age`.
  String? get needSource => profile.value?.sleepNeedSource;

  /// The need the age gives, while the profile's need is that one.
  int? get ageDefaultMin =>
      needSource == 'age' ? profile.value?.sleepNeedMin : null;

  /// The age the profile's birth date gives on the shown day.
  int? get ageYears {
    final birth = profile.value?.birthDate;
    return birth == null ? null : ageYearsOn(birth, todayKey);
  }

  String get todayKey => _today();

  /// The wake time tonight's sleep ends on, by tomorrow's day type.
  String? get tonightWake => plan.value?.nextWake(todayKey);

  /// True when the stored mask leaves tonight off, so the plan has no lights
  /// out time for it.
  bool get tonightOff => plan.value?.nextNightOff(todayKey) ?? false;

  /// Whether today is a night the plan runs.
  bool get todayOnPlan {
    final mask = plan.value?.daysMask;
    if (mask == null || mask.length != weekNightsWindow) return false;
    return mask[dayKeyToDate(todayKey).weekday - 1] == '1';
  }

  /// The nights the plan runs, Monday first.
  List<bool> get planDays {
    final mask = plan.value?.daysMask;
    return [
      for (var index = 0; index < weekNightsWindow; index++)
        mask != null && mask.length == weekNightsWindow
            ? mask[index] == '1'
            : false,
    ];
  }

  int? get wornNights => plan.value?.nightsWorn?.n;

  /// How many nights settle the plan's need.
  int? get learningNights => plan.value?.nightsWorn?.of;

  /// The plan still learns the need from the nights worn.
  bool get learning => plan.value?.nightsWorn?.isLearning ?? false;

  /// The finished nights of the last seven, newest last; today is null.
  List<SleepPlanNight?> get weekNights =>
      sleepNightsEnding(plan.value?.nights, todayKey, window: weekNightsWindow);

  /// The nights of the last seven that hit the plan or came near it.
  int get weekOnPlan => weekNights
      .whereType<SleepPlanNight>()
      .where((night) => night.result != 'miss')
      .length;

  /// The 30 days of daily metrics ending today; a day without one is null.
  List<DayMetric?> get learningDays {
    final byKey = {for (final day in history) day.dayKey: day};
    return [
      for (var index = learningWindowDays - 1; index >= 0; index--)
        byKey[shiftDayKey(todayKey, -index)],
    ];
  }

  /// One sleep score per learning day, null when the night has none.
  List<int?> get learningScores => [
    for (final day in learningDays) day?.sleepScore,
  ];

  /// How many cells of the learning grid are worn nights.
  int get learningWornCells =>
      (wornNights ?? 0).clamp(0, learningWindowDays - 1);

  /// The learning card's 30 cells: each worn night's served band, oldest
  /// first, then today's slot and the empty cells after it. A worn night
  /// without a sleep score has no band, so its cell is empty.
  List<ReadinessBand?> get learningGrid {
    final worn = learningWornCells;
    final days = learningDays;
    return [
      for (var index = 0; index < learningWindowDays; index++)
        index < worn
            ? _learningBand(days[learningWindowDays - 1 - worn + index])
            : null,
    ];
  }

  /// The index of the learning grid's today cell.
  int get learningTodayCell => learningWornCells;

  ReadinessBand? _learningBand(DayMetric? day) =>
      day?.sleepScore == null ? null : day?.readinessBand;

  /// The server's hand note for the plan row, or null.
  String? get note => dayNotes.value?.text(noteSlot);

  /// The mask the wake sheet shows, Monday first.
  List<bool> get draftDays {
    final mask = draftDaysMask.value;
    return [
      for (var index = 0; index < weekNightsWindow; index++)
        mask.length == weekNightsWindow ? mask[index] == '1' : false,
    ];
  }

  /// Opens the wake sheet on the plan's current wake times, or on the times
  /// and days the sheet shows when none are stored.
  void openEditWake() {
    final current = plan.value;
    _weekdayDraft = _seedTime(current?.wakeWeekday);
    _weekendDraft = _seedTime(current?.wakeWeekend);
    wakeTarget.value = WakeTarget.weekdays;
    draftWake.value = _weekdayDraft;
    draftDaysMask.value = _seedMask(current?.daysMask);
    editWakeOpen.value = true;
    _clearSaveReport();
  }

  String _seedTime(String? value) =>
      value == null || value.isEmpty ? defaultWake : value;

  String _seedMask(String? value) =>
      value != null && value.length == weekNightsWindow
      ? value
      : defaultDaysMask;

  void closeEditWake() => editWakeOpen.value = false;

  /// Switches the tiles' target and shows that target's value on the wheel.
  /// Every day also makes the plan run all seven nights.
  void selectWakeTarget(WakeTarget target) {
    wakeTarget.value = target;
    if (target == WakeTarget.everyDay) {
      _weekendDraft = _weekdayDraft;
      draftDaysMask.value = '1111111';
    }
    draftWake.value = target == WakeTarget.weekend
        ? _weekendDraft
        : _weekdayDraft;
    _clearSaveReport();
  }

  /// The wheel's value; every day writes both wake times.
  void setDraftWake(String value) {
    draftWake.value = value;
    switch (wakeTarget.value) {
      case WakeTarget.weekdays:
        _weekdayDraft = value;
      case WakeTarget.weekend:
        _weekendDraft = value;
      case WakeTarget.everyDay:
        _weekdayDraft = value;
        _weekendDraft = value;
    }
    _clearSaveReport();
  }

  /// Flips one of the seven nights the plan runs, Monday first.
  void toggleDraftDay(int index) {
    final mask = [...draftDays];
    if (index < 0 || index >= mask.length) return;
    mask[index] = !mask[index];
    draftDaysMask.value = mask.map((on) => on ? '1' : '0').join();
    _clearSaveReport();
  }

  /// The need the sheet starts on when neither the plan nor the profile has
  /// one (no saved need and no birth date).
  static const int fallbackNeedMin = 450;

  /// Opens the need sheet on the need the plan uses, else the fallback, so
  /// Save stores the value the sheet shows.
  void openEditNeed() {
    draftNeedMin.value = needMin ?? fallbackNeedMin;
    editNeedOpen.value = true;
    _clearSaveReport();
  }

  void closeEditNeed() => editNeedOpen.value = false;

  void selectNeed(int minutes) {
    draftNeedMin.value = minutes;
    _clearSaveReport();
  }

  /// Hands the need back to the age default.
  void useAgeDefault() {
    draftNeedMin.value = null;
    _clearSaveReport();
  }

  /// Stores the wake times and the nights the plan runs.
  Future<bool> saveWake() async {
    if (!canSave) return false;
    final daysMask = wakeTarget.value == WakeTarget.everyDay
        ? '1111111'
        : draftDaysMask.value;
    final update = SleepPlanUpdate(
      wakeWeekday: _weekdayDraft,
      wakeWeekend: _weekendDraft,
      daysMask: daysMask,
    );
    return _send(
      () => _sleep.savePlan(update),
      close: () => editWakeOpen.value = false,
    );
  }

  /// Turns one night of the stored plan on or off (Monday first) and saves
  /// it with the stored wake times. A night left off gets no lights out.
  Future<bool> toggleNight(int index) async {
    final current = plan.value;
    final weekday = current?.wakeWeekday;
    final weekend = current?.wakeWeekend;
    if (!canSave || weekday == null || weekend == null) return false;
    if (index < 0 || index >= weekNightsWindow) return false;
    final mask = planDays;
    mask[index] = !mask[index];
    final update = SleepPlanUpdate(
      wakeWeekday: weekday,
      wakeWeekend: weekend,
      daysMask: mask.map((on) => on ? '1' : '0').join(),
    );
    return _send(() => _sleep.savePlan(update), close: () {});
  }

  /// Stores the need on the profile, then reads the recomputed plan again.
  Future<bool> saveNeed() async {
    if (!canSave) return false;
    final need = draftNeedMin.value;
    return _send(() async {
      await _profile.submitSleepNeed(need);
      final generation = _loadGeneration;
      final refreshed = _refreshPlan();
      final profileRead = _readProfile(generation);
      await profileRead;
      return refreshed;
    }, close: () => editNeedOpen.value = false);
  }

  /// Sends the failed save's draft again.
  Future<bool> retrySave() async {
    final write = _retryWrite;
    final close = _retryClose;
    if (write == null || close == null || !canSave) return false;
    return _send(write, close: close);
  }

  /// Runs one write. A failure closes the sheet and offers Retry with the
  /// same draft; a 4xx keeps the server's message, and offline and loading
  /// never reach the services.
  Future<bool> _send(
    Future<SleepPlan> Function() write, {
    required void Function() close,
  }) async {
    saving.value = true;
    saved.value = false;
    goalSavedMin.value = null;
    saveFailed.value = false;
    saveError.value = null;
    _retryWrite = null;
    _retryClose = null;
    _planVersion++;
    try {
      final stored = await write();
      _planVersion++;
      plan.value = stored;
      close();
      saved.value = true;
      _sleep.markChanged(todayKey);
      return true;
    } on ApiException catch (error) {
      saveFailed.value = true;
      saveError.value = error;
      _retryWrite = write;
      _retryClose = close;
      close();
      AppLogger.instance.log(
        'Sleep plan save failed',
        tag: 'sleep_plan',
        error: error,
      );
      return false;
    } catch (error) {
      saveFailed.value = true;
      _retryWrite = write;
      _retryClose = close;
      close();
      AppLogger.instance.log(
        'Sleep plan save failed',
        tag: 'sleep_plan',
        error: error,
      );
      return false;
    } finally {
      saving.value = false;
    }
  }

  /// Reads the plan again after a need write; a failure keeps the plan shown.
  Future<SleepPlan> _refreshPlan() async {
    final current = plan.value;
    try {
      return await _sleep.fetchPlan();
    } catch (error) {
      AppLogger.instance.log(
        'Sleep plan refresh failed',
        tag: 'sleep_plan',
        error: error,
      );
      if (current != null) return current;
      rethrow;
    }
  }

  void _clearSaveReport() {
    if (saving.value) return;
    goalSavedMin.value = null;
    saved.value = false;
    saveFailed.value = false;
    saveError.value = null;
    _retryWrite = null;
    _retryClose = null;
  }

  Future<void> _readNotes(int generation) async {
    try {
      final fresh = await _notes.fetchDay(todayKey);
      if (generation != _loadGeneration) return;
      dayNotes.value = fresh;
    } catch (error) {
      AppLogger.instance.log(
        'Sleep plan notes failed',
        tag: 'sleep_plan',
        error: error,
      );
    }
  }

  Future<void> _readProfile(int generation) async {
    try {
      final fresh = await _profile.fetchProfile();
      if (generation != _loadGeneration) return;
      profile.value = fresh;
    } catch (error) {
      AppLogger.instance.log(
        'Sleep plan profile failed',
        tag: 'sleep_plan',
        error: error,
      );
    }
  }

  Future<void> _readGoal(int generation) async {
    try {
      final goals = await _goals.fetch();
      if (generation != _loadGeneration) return;
      goalMin.value = goals.sleepMin;
    } catch (error) {
      AppLogger.instance.log(
        'Sleep plan goal failed',
        tag: 'sleep_plan',
        error: error,
      );
    }
  }

  /// Reads the strap's alarms for the Wake buzz row. A strap that does not
  /// answer leaves the row at its not read dash.
  Future<void> _readAlarms() async {
    try {
      await _alarms.read();
    } catch (error) {
      AppLogger.instance.log(
        'Sleep plan alarm read failed',
        tag: 'sleep_plan',
        error: error,
      );
    }
  }

  Future<void> _readHistory(int generation) async {
    try {
      final days = await _daily.fetchRange(
        from: shiftDayKey(todayKey, -(learningWindowDays - 1)),
        to: todayKey,
      );
      if (generation != _loadGeneration) return;
      history.assignAll(days);
    } catch (error) {
      AppLogger.instance.log(
        'Sleep plan history failed',
        tag: 'sleep_plan',
        error: error,
      );
    }
  }
}
