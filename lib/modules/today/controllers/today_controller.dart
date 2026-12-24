import 'dart:async';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/sync/manual_sync_prompt.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/core/utils/stress_zones.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/day_bundle.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/deleted_sleep.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/data/models/sleep_plan.dart';
import 'package:heliolytics/data/models/today_layout.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/models/steps.dart';
import 'package:heliolytics/data/models/strap_battery_status.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/data/models/verdict.dart';
import 'package:heliolytics/data/models/wear_segments.dart';
import 'package:heliolytics/data/models/week_summary.dart';
import 'package:heliolytics/data/models/your_normal.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/check_ins_service.dart';
import 'package:heliolytics/data/services/health/daily_bundle_cache_storage.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/health/today_cards_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/workout/strap_detection_service.dart';
import 'package:heliolytics/data/services/storage/today_layout_storage.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/data/services/sync/sync_kinds.dart'
    as sync_kinds;
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/recovery/controllers/recovery_controller.dart';

/// The Today page states OpenPencil draws (`today/today`, `today/evening` and
/// `today/today-edges`).
enum TodayPageState {
  goodMorning,
  offMorning,
  moderate,
  loading,
  failedToLoad,
  noDataForDay,
  baselineLearning,
  noReadinessScore,
  noSleepSession,
  noActivities,
  partialSignals,
  stale,
  pastDaySelected,
  calendarSheet,
  bluetoothOff,
  bodySectionLoading,
  bodySectionError,
  eveningWindDownSoon,
  eveningWindDownNow,
  batteryLow,
  offline,
  waitingForSync,
  retrying,
  syncFailed,
}

/// The strap chip states OpenPencil draws (`today/stuck-sync` 04,
/// `today/today` 26).
enum TodayStrapChipState {
  connected,
  lowBattery,
  charging,
  batteryUnknown,
  syncFailing,
  syncing,
  bluetoothOff,
  awaySeen,
  awayNeverSeen,
  connecting,
  noStrapPaired,
}

/// The Evening layout's two OpenPencil states (`today/evening`).
enum TodayEveningPhase { windDownSoon, windDownNow }

/// The body card's own load: OpenPencil draws it loading (16) and failed (17) while
/// the rest of the page is loaded.
enum TodayBodyStatus { loading, ready, failed }

/// The five overnight vitals in the order OpenPencil draws them.
enum TodayVital { hrv, rhr, temp, breath, spo2 }

/// One vital's standing against the user's own usual band.
enum TodayVitalStatus { missing, low, high, within }

/// The body card caption: a missing value wins over an off value.
enum TodayBodySummary { allNormal, off, missing }

/// Why a pull to sync stopped: the strap could not be reached, or another
/// failure. The view picks its copy from it.
enum TodaySyncFailure { outOfRange, other }

/// One body card cell: the vital, its number as OpenPencil writes it and where it
/// sits against the user's band.
class TodayVitalRead {
  const TodayVitalRead({required this.vital, required this.status, this.value});

  final TodayVital vital;

  /// The formatted number; null when the served value is null.
  final String? value;

  final TodayVitalStatus status;
}

/// One bar of the stress strip: that hour's mean reading and its zone, both
/// null when the hour had no reading.
class TodayStressBar {
  const TodayStressBar({this.value, this.zone});

  final double? value;
  final StressZone? zone;

  bool get isEmpty => value == null;
}

/// The live workout Today's live card draws (ticket 093), read from
/// WorkoutRecorderService; null while no workout records.
class TodayLiveWorkout {
  const TodayLiveWorkout({
    required this.sportName,
    required this.elapsedSec,
    this.distanceM,
    this.calories,
    this.avgHr,
    this.steps,
    this.paused = false,
  });

  final String sportName;
  final int elapsedSec;
  final double? distanceM;
  final int? calories;
  final int? avgHr;
  final int? steps;
  final bool paused;
}

/// Today: the selected day's recovery, sleep, load, body, stress and
/// activities, the phone's strap state for the top bar, and the Evening
/// countdown from the sleep plan.
class TodayController extends GetxController {
  TodayController({
    required DailyMetricsService metrics,
    required SleepService sleep,
    required ActivitiesService activities,
    required TodayCardsService cards,
    required AuthKeyStorage auth,
    required BandSessionService band,
    required SyncOrchestratorService sync,
    required DailyBundleCacheStorage cache,
    required ConnectivityState connectivity,
    required WindDownReminderStorage reminder,
    required TodayLayoutStorage layout,
    required WorkoutRecorderService recorder,
    required StrapDetectionService detection,
    required TodayDayKeyService dayKey,
    required ProfileService profile,
    required CheckInsService checkIns,
    Stream<void>? goalChanges,
    String? initialDayKey,
    DateTime Function()? now,
  }) : _metrics = metrics,
       _sleep = sleep,
       _activities = activities,
       _cards = cards,
       _auth = auth,
       _band = band,
       _sync = sync,
       _cache = cache,
       _connectivity = connectivity,
       _reminder = reminder,
       _layout = layout,
       _recorder = recorder,
       _detection = detection,
       _dayKey = dayKey,
       _profile = profile,
       _checkIns = checkIns,
       _goalChanges = goalChanges,
       _now = now ?? DateTime.now {
    _lastToday = todayDayKey(now: _now());
    final start = _validDayKey(initialDayKey) ?? _lastToday;
    selectedDayKey = start.obs;
    calendarMonth = _monthOf(dayKeyToDate(start)).obs;
    clock = _now().obs;
  }

  /// The hand note slot this row reads from the notes route.
  static const String noteSlot = 'today.today';

  /// The 29 dots: the 28 days before the shown day plus the shown day.
  static const int dotCount = 29;

  /// The stress strip's bars, ending at the latest reading's hour.
  static const int stressBarCount = 14;

  /// The days the step bars cover, the selected day last.
  static const int stepDayCount = 7;

  /// The morning check-in runs from 05:00 to 12:00 local.
  static const int wakingEndMin = 12 * 60;

  /// The readiness contributors the Recovery card explains; `3 signals`
  /// counts how many of them carry a value.
  static const List<String> readinessSignalNames = [
    'hrv',
    'sleeping_hr',
    'resp_rate',
    'sleep',
  ];

  static final DateFormat _titleFormat = DateFormat('EEE d MMM');
  static final DateFormat _shortDayFormat = DateFormat('EEE d');

  final DailyMetricsService _metrics;
  final SleepService _sleep;
  final ActivitiesService _activities;
  final TodayCardsService _cards;
  final AuthKeyStorage _auth;
  final BandSessionService _band;
  final SyncOrchestratorService _sync;
  final DailyBundleCacheStorage _cache;
  final ConnectivityState _connectivity;
  final WindDownReminderStorage _reminder;
  final TodayLayoutStorage _layout;
  final WorkoutRecorderService _recorder;
  final StrapDetectionService _detection;
  final TodayDayKeyService _dayKey;
  final ProfileService _profile;
  final CheckInsService _checkIns;
  final Stream<void>? _goalChanges;
  final DateTime Function() _now;

  /// The day key of today when the page last looked; a page on that day
  /// follows it to the next.
  late String _lastToday;
  Worker? _newDay;
  Worker? _syncEnded;
  Worker? _liveBattery;
  Worker? _recording;
  StreamSubscription<void>? _regained;

  /// True while a workout records or is paused. It changes only when one
  /// starts or ends, so the page does not redraw on every recorder tick.
  final RxBool workoutRunning = false.obs;

  /// The strap's workout detection as last set; null when it is not known.
  bool? get autoDetect => _detection.enabled.value;

  /// True when the last load could not read the day from the server, so the
  /// page shows saved data or its failed state.
  bool _missedServer = false;

  /// True when the last load could not read the days behind the hero's dots.
  bool _missedHistory = false;

  /// True while the reload for a returned connection runs.
  bool _recovering = false;
  StreamSubscription<String>? _sleepChanges;
  StreamSubscription<String>? _activityChanges;
  StreamSubscription<String>? _checkInChanges;
  StreamSubscription<void>? _profileChanges;
  StreamSubscription<void>? _goalsSaved;

  /// True when a confirmed edit queued one reload for this event-loop turn, so
  /// a write that reports twice does not read the day twice.
  bool _reloadScheduled = false;
  final Set<String> _reloadDays = {};
  bool _reloadAllDays = false;
  bool _closed = false;

  /// The saved strap level at or below which the edges banner draws.
  static const int lowBatteryPercent = 20;

  /// How long before the wind down the evening layout starts, and how long
  /// after lights out it ends. Both in minutes.
  static const int eveningLeadMin = 180;

  static const int _dayMinutes = 24 * 60;

  /// The day the page opens on. The hero and calendar change it.
  late final RxString selectedDayKey;

  /// The first day of the month the calendar sheet shows.
  late final Rx<DateTime> calendarMonth;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rx<TodayBodyStatus> bodyStatus = TodayBodyStatus.loading.obs;

  /// The selected day's daily metrics; null when the server has no row.
  final Rxn<DayMetric> day = Rxn<DayMetric>();
  final Rxn<SleepDay> sleep = Rxn<SleepDay>();

  /// The loaded day's entry in the deleted-sleep list while its restore window
  /// is open. Read only when the day has no main session.
  final Rxn<DeletedSleep> deletedSleep = Rxn<DeletedSleep>();

  /// The day's activities, oldest first.
  final RxList<ActivityMetric> activities = <ActivityMetric>[].obs;

  /// The user's own bands for the selected day.
  final Rxn<YourNormal> normal = Rxn<YourNormal>();

  /// The server's hand note lines for the loaded day.
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// The selected day's hourly stress, for the strip. It loads beside the
  /// page and fails on its own, so the strip draws empty bars instead.
  final Rxn<StressDaySummary> stressDay = Rxn<StressDaySummary>();

  /// The sleep plan the Evening layout counts down to. It loads beside the
  /// page and is applied as soon as it lands, so the Evening layout draws
  /// through the page's loading, failed and empty states. A failure or no
  /// plan leaves the morning layout all day; the saved copy on the phone
  /// answers while offline.
  final Rxn<SleepPlan> plan = Rxn<SleepPlan>();

  /// The day's steps by hour, its goal and the usual count by now.
  final Rxn<StepsDay> stepsDay = Rxn<StepsDay>();

  /// The week the Your week row draws.
  final Rxn<WeekSummary> weekSummary = Rxn<WeekSummary>();

  /// The live workout the during moment draws. Ticket 091 feeds it from
  /// WorkoutRecorderService; until that service exists it stays null.
  /// The studio's current recording, as the During moment draws it.
  TodayLiveWorkout? get liveWorkout {
    final recording = _recorder.recording.value;
    if (recording == null) return null;
    final session = recording.session;
    if (session.state == WorkoutSessionState.finished) return null;
    final sport = sportById(session.sportId);
    return TodayLiveWorkout(
      sportName: sport?.name ?? session.sportId,
      elapsedSec: session.elapsedSec ?? 0,
      distanceM: session.distanceM?.toDouble(),
      calories: recording.kcal,
      avgHr: recording.avgBpm,
      steps: session.steps,
      paused: session.state == WorkoutSessionState.paused,
    );
  }

  /// The wall clock the Evening layout reads. The timer below moves it once a
  /// minute, so an Obx that draws the evening redraws on its own.
  late final Rx<DateTime> clock;

  /// The 30 days ending on the loaded day, oldest first.
  final RxList<DayMetric> history = <DayMetric>[].obs;

  /// The day the loaded data belongs to: the selected day, or the newest
  /// saved day while the page is stale.
  final RxnString loadedDayKey = RxnString();
  final RxnString newestSavedDayKey = RxnString();
  final Rxn<DateTime> lastSyncedAt = Rxn<DateTime>();
  final RxnInt batteryPercent = RxnInt();

  /// The served wear segments for today, the source of the partial-day card
  /// and its explained sheet.
  final Rxn<WearSegmentsDay> wearDay = Rxn<WearSegmentsDay>();

  /// True while the explained sheet is over the page.
  final RxBool partialDaySheetOpen = false.obs;

  /// True while the page draws a saved copy because the phone cannot reach
  /// the server.
  bool get offline => _connectivity.offline.value;

  /// True when the last day read failed because the phone is signed out.
  final RxBool signedOut = false.obs;

  final RxBool calendarOpen = false.obs;
  final RxBool bluetoothPromptOpen = false.obs;
  final Rx<BandRadioState?> bluetoothState = Rx<BandRadioState?>(null);

  StreamSubscription<BandRadioState>? _radio;
  Timer? _clockTimer;

  /// Radio events the stream has reported. A radio read that began before an
  /// event is older than it, so it never overwrites the state the event set.
  int _radioEvents = 0;

  /// The Bluetooth notice is opened once per app run, so a reload does not
  /// nag after the owner dismissed it.
  bool _bluetoothNoticeShown = false;
  int _generation = 0;

  /// True from the moment a sync entry claims it until its run ends. A pull,
  /// a button tap and Retry share it, so only one Bluetooth read and one run
  /// start.
  bool _syncEntryBusy = false;

  /// True when the last run threw instead of publishing an outcome, so the
  /// page still shows its failed state. Observable: a thrown run changes no
  /// served value, so only this marks the page for a redraw.
  final RxBool _syncThrew = false.obs;

  @override
  void onInit() {
    super.onInit();
    _startClock();
    workoutRunning.value = liveWorkout != null;
    _recording = ever(
      _recorder.recording,
      (_) => workoutRunning.value = liveWorkout != null,
    );
    _newDay = ever<String>(_dayKey.today, _onNewDay);
    _syncEnded = ever<SyncRunSnapshot>(_sync.run, _onSyncRun);
    _liveBattery = ever<StrapBatteryStatus?>(_band.batteryStatus, (status) {
      if (status != null) batteryPercent.value = status.level;
    });
    _regained = _connectivity.connectionRegained.listen(
      (_) => _onConnectionRegained(),
    );
    _sleepChanges = _sleep.changes.listen(_onSleepChanged);
    _activityChanges = _activities.changes.listen(_onActivityChanged);
    _checkInChanges = _checkIns.changes.listen(_onCheckInChanged);
    // Profile values feed the server's metrics for every day, so a change
    // marks all saved days stale and reads the page once.
    _profileChanges = _profile.changes.listen(
      (_) => _scheduleReload(allDays: true),
    );
    // The step goal is drawn from the steps route, so a saved goal reads again.
    _goalsSaved = _goalChanges?.listen((_) => _scheduleReload());
    unawaited(load());
  }

  @override
  void onClose() {
    _closed = true;
    _newDay?.dispose();
    _syncEnded?.dispose();
    _liveBattery?.dispose();
    _recording?.dispose();
    unawaited(_regained?.cancel());
    _generation++;
    _clockTimer?.cancel();
    _clockTimer = null;
    unawaited(_radio?.cancel());
    unawaited(_sleepChanges?.cancel());
    unawaited(_activityChanges?.cancel());
    unawaited(_checkInChanges?.cancel());
    unawaited(_profileChanges?.cancel());
    unawaited(_goalsSaved?.cancel());
    super.onClose();
  }

  /// Reads the page once more when the connection returns to a page that
  /// shows offline or saved data.
  void _onConnectionRegained() {
    stillOffline.value = false;
    if (_recovering || !(offline || _missedServer)) return;
    _recovering = true;
    unawaited(load().whenComplete(() => _recovering = false));
  }

  /// Sleep on a day the page draws changed: drop its saved bundle and read
  /// again so the cards show the server's new totals.
  void _onSleepChanged(String dayKey) => _reloadChangedDay(dayKey);

  /// A workout on a day the page draws changed: the server recomputed that
  /// day, its week and the dots, so read them again.
  void _onActivityChanged(String dayKey) => _reloadChangedDay(dayKey);

  /// Today's check-in changed. A past page has nothing to refresh unless it
  /// is showing the day the answer belongs to.
  void _onCheckInChanged(String dayKey) {
    if (dayKey != selectedDayKey.value && dayKey != dataDayKey) return;
    _scheduleReload(changedDay: dayKey);
  }

  void _reloadChangedDay(String dayKey) {
    if (!_affectsPage(dayKey)) return;
    _scheduleReload(changedDay: dayKey);
  }

  /// True when [dayKey] is the shown day, the day its data came from, or one
  /// of the 29 dots and the load bars.
  bool _affectsPage(String dayKey) {
    final shown = selectedDayKey.value;
    if (dayKey == shown || dayKey == dataDayKey) return true;
    final first = shiftDayKey(shown, -(dotCount - 1));
    return dayKey.compareTo(first) >= 0 && dayKey.compareTo(shown) <= 0;
  }

  /// Reads the page once for every burst of confirmed changes. The saved day
  /// of each changed day is dropped first, so the read that follows cannot
  /// answer with data from before the write. A change that moves every day
  /// ([allDays]) marks all saved days stale instead: each is read again first
  /// and stays as the offline fallback.
  void _scheduleReload({String? changedDay, bool allDays = false}) {
    if (_closed) return;
    if (changedDay != null) _reloadDays.add(changedDay);
    if (allDays) _reloadAllDays = true;
    if (_reloadScheduled) return;
    _reloadScheduled = true;
    // A timer turn, not a microtask: a write that reports through a broadcast
    // stream can deliver one event per microtask, and every event in the same
    // turn belongs to the same refresh.
    Timer.run(() async {
      _reloadScheduled = false;
      if (_closed) return;
      final days = {..._reloadDays};
      final all = _reloadAllDays;
      _reloadDays.clear();
      _reloadAllDays = false;
      if (all) await _cache.markAllStale();
      for (final day in days) {
        await _cache.delete(day);
      }
      if (_closed) return;
      await load();
    });
  }

  /// A run Today did not start (the shell's auto-connect, Strap, You) ended.
  /// Only an accepted upload can have changed the day; a failed or empty run
  /// refreshes the phone's own facts and leaves the loaded cards in place.
  void _onSyncRun(SyncRunSnapshot run) {
    if (!run.hasEnded || _syncEntryBusy) return;
    if (run.outcome is SyncAccepted) {
      unawaited(load());
      return;
    }
    unawaited(_refreshDeviceFacts());
  }

  /// A new IST day: a page that showed the old today moves to the new one;
  /// a page on a past day stays on it.
  void _onNewDay(String newToday) {
    final followedToday = selectedDayKey.value == _lastToday;
    _lastToday = newToday;
    clock.value = _now();
    if (followedToday) unawaited(selectDay(newToday));
  }

  /// Re-reads the clock every minute so the Evening layout starts and ends
  /// on time while the page stays open.
  void _startClock() {
    clock.value = _now();
    _clockTimer ??= Timer.periodic(const Duration(minutes: 1), (_) {
      clock.value = _now();
    });
  }

  /// Counts [load] calls, so a row with its own route reads again with the
  /// page.
  final RxInt loadCount = 0.obs;

  /// Reads the loaded day and everything its cards draw, in parallel. The
  /// body card and the hand note fail on their own; every other failure shows
  /// the page's failed state.
  ///
  /// The page blanks only when the shown day changes or it is not loaded yet.
  /// A refresh of the same loaded day keeps the last confirmed values on
  /// screen and swaps each one in as its read confirms.
  Future<void> load() async {
    final generation = ++_generation;
    _missedServer = false;
    _missedHistory = false;
    loadCount.value++;
    await _cache.bindAccount(_metrics.server.account);
    if (generation != _generation) return;
    final keepValues = _holdsConfirmed(dataDayKey);
    if (!keepValues) _blank();

    _listenToBluetooth();

    final facts = await _readDeviceFacts();
    if (generation != _generation) return;
    _applyDeviceFacts(facts);
    await _showBluetoothNoticeIfOff();

    final target = dataDayKey;
    if (keepValues && !_holdsConfirmed(target)) _blank();
    final notes = _cards.notes(target);
    final bands = _cards.normal(target);
    final range = _fetchRange(target);
    final bundle = _fetchBundle(target, generation);
    final stress = _cards.stress(target).then((value) {
      if (generation == _generation) stressDay.value = value;
    });
    final planRead = _fetchPlan();
    // Keep the last confirmed steps and week when a refresh fails.
    final steps = _cards.steps(target).then((value) {
      if (generation == _generation && value != null) stepsDay.value = value;
    });
    final week = _cards.week(target).then((value) {
      if (generation == _generation && value != null) weekSummary.value = value;
    });
    final wearRead = _cards.wear(todayKey);
    _settleLater(bands);
    _settleLater(range);
    // The plan lands on its own so the Evening layout can draw while the day
    // is still loading or has failed; load still awaits it before it returns.
    unawaited(
      planRead.then((loaded) {
        if (generation != _generation) return;
        plan.value = loaded;
      }),
    );

    DayBundle? loaded;
    Object? failure;
    try {
      loaded = await bundle;
    } catch (error) {
      failure = error;
    }
    // A newer load owns the page now; this one must not flip its status.
    if (generation != _generation) return;
    if (failure == null) {
      status.value = LoadStatus.ready;
      signedOut.value = false;
    } else if (failure is ApiException) {
      _clearValues();
      status.value = LoadStatus.failed;
      signedOut.value =
          failure.type == ApiFailureType.unauthorized;
    } else {
      AppLogger.instance.log('Today day failed', tag: 'today', error: failure);
      _clearValues();
      status.value = LoadStatus.failed;
      signedOut.value = false;
    }

    loadedDayKey.value = target;
    if (loaded != null) {
      day.value = loaded.day;
      sleep.value = loaded.sleep;
      activities.assignAll(
        [...loaded.activities]
          ..sort((a, b) => a.startedAt.compareTo(b.startedAt)),
      );
    }

    final deletedRead = loaded != null && loaded.sleep?.main == null
        ? _readDeleted(target, generation)
        : null;
    if (loaded != null && loaded.sleep?.main != null) {
      deletedSleep.value = null;
    }

    try {
      final days = await range;
      if (generation != _generation) return;
      if (status.value == LoadStatus.ready) history.assignAll(days);
    } catch (error) {
      if (generation == _generation) _missedHistory = true;
      AppLogger.instance.log(
        'Today history failed',
        tag: 'today',
        error: error,
      );
    }

    try {
      final read = await bands;
      if (generation != _generation) return;
      normal.value = read;
      bodyStatus.value = TodayBodyStatus.ready;
    } catch (error) {
      if (generation != _generation) return;
      AppLogger.instance.log('Today body failed', tag: 'today', error: error);
      bodyStatus.value = TodayBodyStatus.failed;
    }

    final notesRead = await notes;
    if (generation != _generation) return;
    dayNotes.value = notesRead;
    await stress;
    await planRead;
    await steps;
    await week;
    await deletedRead;
    final wear = await wearRead;
    if (generation != _generation) return;
    wearDay.value = wear;
  }

  /// Reads whether the user deleted [dayKey]'s main sleep and can still
  /// restore it. A failure leaves the tile saying the night was not worn.
  Future<void> _readDeleted(String dayKey, int generation) async {
    DeletedSleep? found;
    try {
      final list = await _sleep.fetchDeleted();
      final now = _now().toUtc();
      for (final item in list.items) {
        if (item.nap || item.dayKey != dayKey) continue;
        if (!item.restoreUntil.isAfter(now)) continue;
        found = item;
        break;
      }
    } catch (error) {
      AppLogger.instance.log(
        'Today deleted sleep failed',
        tag: 'today',
        error: error,
      );
    }
    if (generation != _generation) return;
    deletedSleep.value = found;
  }

  /// True when the page shows a confirmed load of [dayKey], so a refresh of
  /// that day keeps its values on screen.
  bool _holdsConfirmed(String dayKey) =>
      status.value == LoadStatus.ready && loadedDayKey.value == dayKey;

  /// The page's own load state: every value blank, the cards loading.
  void _blank() {
    status.value = LoadStatus.loading;
    bodyStatus.value = TodayBodyStatus.loading;
    _clearValues();
  }

  void _clearValues() {
    day.value = null;
    sleep.value = null;
    deletedSleep.value = null;
    activities.clear();
    normal.value = null;
    dayNotes.value = null;
    stressDay.value = null;
    stepsDay.value = null;
    weekSummary.value = null;
    // The plan is not cleared: the Evening layout stays up while the new
    // read runs, so a reload does not flash the morning layout.
    history.clear();
    wearDay.value = null;
  }

  /// True while the offline banner's Retry reads the day.
  final RxBool retryingOffline = false.obs;

  /// True when the last offline Retry still found no server.
  final RxBool stillOffline = false.obs;

  /// Retry on the offline banner: busy until the read ends, and a second tap
  /// meanwhile does nothing.
  Future<void> retryOffline() async {
    if (retryingOffline.value) return;
    retryingOffline.value = true;
    stillOffline.value = false;
    try {
      await load();
      stillOffline.value = offline;
    } finally {
      retryingOffline.value = false;
    }
  }

  /// Reads again what the last load could not: the whole day when any of it is
  /// missing, else only the body card. Does nothing when nothing failed.
  Future<void> retryFailed() async {
    if (_missedServer || _missedHistory || status.value == LoadStatus.failed) {
      await load();
    } else if (bodyStatus.value == TodayBodyStatus.failed) {
      await retryBody();
    }
  }

  /// Loads only the body card again after its own failure.
  Future<void> retryBody() async {
    final generation = _generation;
    bodyStatus.value = TodayBodyStatus.loading;
    normal.value = null;
    try {
      final read = await _cards.normal(displayedDayKey);
      if (generation != _generation) return;
      normal.value = read;
      bodyStatus.value = TodayBodyStatus.ready;
    } catch (error) {
      if (generation != _generation) return;
      AppLogger.instance.log(
        'Today body retry failed',
        tag: 'today',
        error: error,
      );
      bodyStatus.value = TodayBodyStatus.failed;
    }
  }

  /// The page state OpenPencil names, from the loaded data. Priority: the page's own
  /// load, then the two overlays, then the config and failed states, then the
  /// phone banners (in the Evening the offline notice carries the saved plan
  /// and draws before the day's emptiness; the morning one carries Retry),
  /// then the day's emptiness, then staleness, then the low battery banner,
  /// then a failed sync's banner over the kept day, then the past selection,
  /// then the clock's Evening layout, then the body card's own load, then the
  /// recovery, sleep, body and activity states, and last the verdict's
  /// morning variant.
  TodayPageState get state => _state(edges: true);

  /// The page under the phone banners: the same list without the offline and
  /// low battery notices, so the view can draw what the banner sits over.
  TodayPageState get baseState => _state(edges: false);

  TodayPageState _state({required bool edges}) {
    if (status.value == LoadStatus.loading) return TodayPageState.loading;
    if (calendarOpen.value) return TodayPageState.calendarSheet;
    if (bluetoothPromptOpen.value) return TodayPageState.bluetoothOff;
    if (status.value == LoadStatus.failed) {
      return TodayPageState.failedToLoad;
    }
    // The Evening keeps the saved plan on the phone even when the day is not
    // there, so its offline notice draws before the day's emptiness.
    if (edges && offline && isEvening) return TodayPageState.offline;
    if (!hasDayData) {
      if (!offline && _waitingForLastNight) {
        return syncRunning
            ? TodayPageState.retrying
            : TodayPageState.waitingForSync;
      }
      return TodayPageState.noDataForDay;
    }
    if (edges && offline) return TodayPageState.offline;
    if (isStale) return TodayPageState.stale;
    if (edges && batteryLow) return TodayPageState.batteryLow;
    // A failed pull or strap sync keeps the saved day on screen under the
    // banner; a refresh in flight keeps it there too, with the progress strip.
    if (isTodaySelected && syncFailed != null) {
      return TodayPageState.syncFailed;
    }
    if (!isTodaySelected) return TodayPageState.pastDaySelected;
    final phase = eveningPhase;
    if (phase == TodayEveningPhase.windDownNow) {
      return TodayPageState.eveningWindDownNow;
    }
    if (phase == TodayEveningPhase.windDownSoon) {
      return TodayPageState.eveningWindDownSoon;
    }
    if (bodyStatus.value == TodayBodyStatus.loading) {
      return TodayPageState.bodySectionLoading;
    }
    if (bodyStatus.value == TodayBodyStatus.failed) {
      return TodayPageState.bodySectionError;
    }
    if (readinessStatus == ReadinessStatus.calibrating) {
      return TodayPageState.baselineLearning;
    }
    if (readiness == null) return TodayPageState.noReadinessScore;
    if (mainSleep == null) return TodayPageState.noSleepSession;
    if (missingVitalCount > 0) return TodayPageState.partialSignals;
    if (activities.isEmpty) return TodayPageState.noActivities;
    return switch (day.value?.verdict) {
      Verdict.push => TodayPageState.goodMorning,
      Verdict.rest => TodayPageState.offMorning,
      _ => TodayPageState.moderate,
    };
  }

  /// The hand note for this row on the loaded day, or null when the server
  /// has none. The state's own line is drawn from the state, not from here.
  String? get note => dayNotes.value?.text(noteSlot);

  /// The hand note the Edit Today row reads from the same notes payload.
  String? get editNote => dayNotes.value?.text('today.edit-today');

  /// The cards below the recovery hero, pinned first in their saved order,
  /// then the rest by time of day. Hidden cards are left out.
  List<TodayCardId> get visibleCards {
    final pinned = _layout.pinned;
    final hidden = _layout.hidden;
    return [
      for (final id in pinned)
        if (!hidden.contains(id)) id,
      for (final id in TodayCardId.values)
        if (!pinned.contains(id) && !hidden.contains(id)) id,
    ];
  }

  /// Shows every card again while keeping the pins.
  Future<void> showAllCards() => _layout.showAll();

  /// True when the selected day is the local today.
  bool get isTodaySelected => selectedDayKey.value == todayKey;

  /// The plan the Evening layout counts down to; null when none is set or
  /// the route failed.
  SleepPlan? get sleepPlan => plan.value;

  /// True from three hours before the wind down until three hours after
  /// lights out, on the local today. Past midnight stays in the window.
  bool get isEvening => eveningPhase != null;

  /// The Evening state OpenPencil names, null while the morning layout applies.
  ///
  /// The window runs on the IST wall clock from the wind down minus the
  /// evening lead to lights out plus the lead, and wraps past midnight.
  TodayEveningPhase? get eveningPhase {
    final wind = _windDownMin;
    final bed = plan.value?.bedtimeMin;
    if (wind == null || bed == null || !isTodaySelected) return null;
    final offset = (_wallMinutes - wind) % _dayMinutes;
    final windDownSpan = (bed - wind) % _dayMinutes;
    if (offset >= _dayMinutes - eveningLeadMin) {
      return TodayEveningPhase.windDownSoon;
    }
    if (offset < windDownSpan + eveningLeadMin) {
      return TodayEveningPhase.windDownNow;
    }
    return null;
  }

  /// Whole minutes to the wind-down start; 0 once it has passed.
  int? get minutesToWindDown {
    final phase = eveningPhase;
    if (phase == null) return null;
    if (phase == TodayEveningPhase.windDownNow) return 0;
    final wind = _windDownMin;
    if (wind == null) return null;
    return (wind - _wallMinutes) % _dayMinutes;
  }

  /// The clock time the wind down starts, `22:10` in OpenPencil.
  String? get windDownTime => plan.value?.windDownTime;

  /// The lights-out time the plan computes, `22:45` in OpenPencil.
  String? get bedtime => plan.value?.bedtime;

  /// How far the wind down runs: 0 before it starts, then the share of the
  /// way to lights out, and 1 from lights out on.
  double get windDownProgress {
    final wind = _windDownMin;
    final bed = plan.value?.bedtimeMin;
    if (wind == null || bed == null) return 0;
    final span = (bed - wind) % _dayMinutes;
    if (span == 0) return 1;
    final offset = (_wallMinutes - wind) % _dayMinutes;
    if (offset >= _dayMinutes - eveningLeadMin) return 0;
    return (offset / span).clamp(0.0, 1.0);
  }

  /// The sleep debt for the coming night in minutes; null until served.
  int? get sleepDebtMin => day.value?.sleepDebtMin;

  /// True on today while last night cannot be known yet: before the waking
  /// window opens (05:00 IST), or before the strap has synced since then. A
  /// missing session is then not yet a night without the strap.
  bool get nightAhead {
    if (!isTodaySelected) return false;
    if (_wallMinutes < wakingStartMin) return true;
    final last = lastSyncedAt.value;
    if (last == null) return true;
    final wall = istWallClock(last);
    final syncedDay = dayKeyFor(wall);
    return syncedDay != todayKey ||
        wall.hour * 60 + wall.minute < wakingStartMin;
  }

  /// True while Today shows the morning check-in: the local today, from
  /// 05:00 to 12:00 IST (the old waking window).
  bool get showsCheckIn =>
      isTodaySelected &&
      _wallMinutes >= wakingStartMin &&
      _wallMinutes < wakingEndMin;

  /// True on the evening of the week's last day (IST), when the week summary
  /// loaded: the evening recaps the week that ends today.
  bool get showsYourWeek =>
      isEvening &&
      weekSummary.value != null &&
      daysSinceWeekStart(
            dayKeyToDate(todayKey).weekday,
            displayWeekStartDay(),
          ) ==
          6;

  /// The newest recorded workout of the loaded day.
  ActivityMetric? get lastWorkout {
    ActivityMetric? newest;
    for (final activity in activities) {
      if (activity.kind != ActivityKind.workout) continue;
      if (newest == null || activity.endedAt.isAfter(newest.endedAt)) {
        newest = activity;
      }
    }
    return newest;
  }

  /// The user's own steps goal.
  int? get stepsGoal => stepsDay.value?.goal;

  /// Whole minutes until the plan's lights out, wrapping past midnight.
  int? get minutesToBedtime {
    final bedtime = plan.value?.bedtimeMin;
    if (bedtime == null) return null;
    return (bedtime - _wallMinutes) % _dayMinutes;
  }

  /// The minutes from the plan's lights out to its wake time.
  int? get plannedSleepMin {
    final bed = plan.value?.bedtimeMin;
    final wake = _clockMinutes(plan.value?.wakeWeekday);
    if (bed == null || wake == null) return null;
    return (wake - bed) % _dayMinutes;
  }

  /// The sports the loaded day recorded, each named once, in order.
  List<String> get daySportNames {
    final names = <String>[];
    for (final activity in activities) {
      final title = activity.title;
      if (!names.contains(title)) names.add(title);
    }
    return names;
  }

  /// Parses `HH:MM` into minutes after midnight.
  int? _clockMinutes(String? text) {
    if (text == null) return null;
    final parts = text.split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    return hour * 60 + minute;
  }

  /// The night's efficiency share, as the server computes it.
  int? get sleepEfficiency => day.value?.sleepEfficiencyPct;

  /// The times the shown night woke; null without a full stage timeline.
  int? get wakeCount => TrendsService.wakeEventsOf(mainSleep);

  /// The saved strap level is at or below the edges banner's threshold.
  bool get batteryLow {
    final level = batteryPercent.value;
    return level != null && level <= lowBatteryPercent;
  }

  /// The phone's wind-down reminder switch, off until the user turns it on.
  bool get reminderOn => _reminder.enabled.value;

  int? get _windDownMin => plan.value?.windDownMin;

  /// The IST wall clock the evening reads, as minutes after midnight.
  int get _wallMinutes {
    final wall = istWallClock(clock.value);
    return wall.hour * 60 + wall.minute;
  }

  /// True when the selected day is after the local today.
  bool isFutureDay(String dayKey) => dayKey.compareTo(todayKey) > 0;

  /// The newest saved day is older than today and the last sync is at least a
  /// whole day old, so the page shows that saved day instead.
  bool get isStale {
    final newest = newestSavedDayKey.value;
    final last = lastSyncedAt.value;
    if (!isTodaySelected) return false;
    if (newest == null || newest.compareTo(todayKey) >= 0) return false;
    final days = _wholeDaysSince(last);
    return days != null && days >= 1;
  }

  /// The day the page shows: the selected day, or the newest saved day while
  /// [isStale].
  String get displayedDayKey {
    if (isStale) return newestSavedDayKey.value!;
    return loadedDayKey.value ?? selectedDayKey.value;
  }

  /// The day the next load reads.
  String get dataDayKey {
    final newest = newestSavedDayKey.value;
    final last = lastSyncedAt.value;
    if (isTodaySelected &&
        newest != null &&
        newest.compareTo(todayKey) < 0 &&
        (_wholeDaysSince(last) ?? 0) >= 1) {
      return newest;
    }
    return selectedDayKey.value;
  }

  /// Whole days since the last sync, or null when it never synced.
  int? get notSyncedDays => _wholeDaysSince(lastSyncedAt.value);

  int? _wholeDaysSince(DateTime? at) {
    if (at == null) return null;
    final days = _now().toUtc().difference(at.toUtc()).inDays;
    return days < 0 ? 0 : days;
  }

  /// `Mon 30 Nov` for the top bar.
  String get title => _formatDay(selectedDayKey.value, _titleFormat);

  /// The title of the day a header swipe would land on: the day before for a
  /// drag to the right, the day after for a drag to the left. Today has no day
  /// after it, so a left drag keeps the title still.
  String get swipeTargetTitle {
    final dx = headerSwipe.value;
    if (dx == 0) return title;
    if (dx > 0) {
      return _formatDay(shiftDayKey(selectedDayKey.value, -1), _titleFormat);
    }
    if (isTodaySelected) return title;
    return _formatDay(shiftDayKey(selectedDayKey.value, 1), _titleFormat);
  }

  /// `Sat 28` for the recovery card's day chip.
  String get displayedShortDay => _formatDay(displayedDayKey, _shortDayFormat);

  /// `Sat 28` for the failed state's last good day, or null.
  String? get newestSavedShortDay {
    final key = newestSavedDayKey.value;
    return key == null ? null : _formatDay(key, _shortDayFormat);
  }

  String get todayKey => todayDayKey(now: _now());

  int? get readiness => day.value?.readiness;

  ReadinessBand? get readinessBand => day.value?.readinessBand;

  Verdict? get verdict => day.value?.verdict;

  ReadinessStatus? get readinessStatus =>
      day.value?.readinessComponents?.status;

  /// The 29 dots: one `readinessBand` per day ending on the shown day, the
  /// shown day last. A day without a band is null.
  List<ReadinessBand?> get dots {
    final byKey = {for (final entry in history) entry.dayKey: entry};
    final end = displayedDayKey;
    return [
      for (var index = dotCount - 1; index >= 0; index--)
        byKey[shiftDayKey(end, -index)]?.readinessBand,
    ];
  }

  /// The calibration dots' filled count, from the served baseline nights.
  int get calibrationNights =>
      day.value?.readinessComponents?.baselineNights ?? 0;

  /// How many nights settle the baseline; the same target Recovery uses.
  int get calibrationTarget => RecoveryController.calibrationNights;

  /// `3 signals`: the readiness contributors that carry a value.
  int get signalsCount {
    final contributors = day.value?.readinessComponents?.contributors;
    if (contributors == null) return 0;
    var count = 0;
    for (final entry in contributors) {
      if (entry.value == null) continue;
      if (readinessSignalNames.contains(entry.name)) count++;
    }
    return count;
  }

  /// The number of readiness signals that carry a value, over the count the
  /// card explains.
  int get signalTotal => readinessSignalNames.length;

  /// One step count per day ending on the shown day, the shown day last.
  List<int?> get stepBars {
    final byKey = {for (final entry in history) entry.dayKey: entry};
    final end = displayedDayKey;
    return [
      for (var index = stepDayCount - 1; index >= 0; index--)
        byKey[shiftDayKey(end, -index)]?.steps,
    ];
  }

  double? get trainingLoad => day.value?.trainingLoad;

  int? get steps => day.value?.steps;

  /// The whole day's calories. Never the workout calories.
  int? get dayCaloriesKcal => day.value?.dayCaloriesKcal;

  double? get stressAvg => day.value?.stressAvg;

  StressZone? get stressZone {
    final value = stressAvg;
    return value == null ? null : stressZoneOf(value);
  }

  /// The strip's 14 bars, oldest first: the hourly means ending at the latest
  /// reading's hour. An hour with no reading is an empty bar.
  List<TodayStressBar> get stressBars {
    final values = <int, double?>{
      for (final point in stressDay.value?.hours ?? const <StressHourPoint>[])
        point.hour: point.value,
    };
    final end = _stressEndHour(values);
    return [
      for (var offset = stressBarCount - 1; offset >= 0; offset--)
        _stressBar(values[(end - offset) % 24]),
    ];
  }

  TodayStressBar _stressBar(double? value) => value == null
      ? const TodayStressBar()
      : TodayStressBar(value: value, zone: stressZoneOf(value));

  /// The hour the strip ends on: the latest reading's IST hour, else the last
  /// hour with a reading, else the current hour.
  int _stressEndHour(Map<int, double?> values) {
    final latest = stressDay.value?.latestAt;
    if (latest != null) return istWallClock(latest).hour;
    for (var hour = 23; hour >= 0; hour--) {
      if (values[hour] != null) return hour;
    }
    return istWallClock(_now()).hour;
  }

  SleepSession? get mainSleep => sleep.value?.main;

  /// True when the day has a nap but no night: the strap was worn.
  bool get napOnly =>
      mainSleep == null && (sleep.value?.naps.isNotEmpty ?? false);

  /// True when the day has no main sleep because the user deleted it.
  bool get sleepDeleted => mainSleep == null && deletedSleep.value != null;

  int? get sleepScore => mainSleep?.score;

  /// The five body cells, each against the user's own band.
  List<TodayVitalRead> get vitals {
    final metric = day.value;
    final spo2 = metric != null && metric.hasMeasuredSpo2
        ? metric.spo2Avg
        : null;
    return [
      _vital(TodayVital.hrv, metric?.hrvRmssd, 'hrv'),
      _vital(TodayVital.rhr, metric?.restingHr, 'rhr'),
      _vital(
        TodayVital.temp,
        metric?.skinTempDeviationC,
        'temp',
        decimals: 1,
        signed: true,
      ),
      _vital(TodayVital.breath, metric?.respRate, 'breath', decimals: 1),
      _vital(TodayVital.spo2, spo2, null),
    ];
  }

  int get missingVitalCount =>
      vitals.where((v) => v.status == TodayVitalStatus.missing).length;

  int get offVitalCount => vitals
      .where(
        (v) =>
            v.status == TodayVitalStatus.low ||
            v.status == TodayVitalStatus.high,
      )
      .length;

  /// The body caption: a missing value wins over an off value.
  TodayBodySummary get bodySummary {
    if (missingVitalCount > 0) return TodayBodySummary.missing;
    if (offVitalCount > 0) return TodayBodySummary.off;
    return TodayBodySummary.allNormal;
  }

  /// True when the server served anything the page can draw for the day.
  bool get hasDayData {
    final metric = day.value;
    if (metric != null) {
      if (metric.readiness != null ||
          metric.readinessBand != null ||
          metric.readinessComponents != null ||
          metric.steps != null ||
          metric.trainingLoad != null ||
          metric.stressAvg != null ||
          metric.sleepScore != null ||
          metric.sleepMins != null ||
          metric.dayCaloriesKcal != null ||
          metric.hrvRmssd != null ||
          metric.restingHr != null ||
          metric.respRate != null ||
          metric.spo2Avg != null ||
          metric.skinTempDeviationC != null) {
        return true;
      }
    }
    return mainSleep != null || activities.isNotEmpty;
  }

  /// Opens the calendar on the selected day's month.
  void openCalendar() {
    calendarMonth.value = _monthOf(_safeDate(selectedDayKey.value));
    calendarOpen.value = true;
  }

  void closeCalendar() => calendarOpen.value = false;

  /// True when the month after the shown one is not after the current month.
  bool get canShowNextMonth {
    final next = DateTime.utc(
      calendarMonth.value.year,
      calendarMonth.value.month + 1,
    );
    final today = istToday(now: _now());
    return next.year < today.year ||
        (next.year == today.year && next.month <= today.month);
  }

  void showPreviousMonth() {
    final month = calendarMonth.value;
    calendarMonth.value = DateTime.utc(month.year, month.month - 1);
  }

  void showNextMonth() {
    if (!canShowNextMonth) return;
    final month = calendarMonth.value;
    calendarMonth.value = DateTime.utc(month.year, month.month + 1);
  }

  /// Picks a day and reloads it. A future day is ignored.
  Future<void> selectDay(String dayKey) async {
    if (_validDayKey(dayKey) == null || isFutureDay(dayKey)) return;
    final changed = dayKey != selectedDayKey.value;
    calendarOpen.value = false;
    if (!changed && status.value == LoadStatus.ready) return;
    selectedDayKey.value = dayKey;
    await load();
  }

  Future<void> goToToday() => selectDay(todayKey);

  /// Moves the page one day back. The header swipe and arrow use it.
  Future<void> showPreviousDay() =>
      selectDay(shiftDayKey(selectedDayKey.value, -1));

  /// Moves the page one day forward. Today has no next day, so it stays.
  Future<void> showNextDay() async {
    if (isTodaySelected) return;
    await selectDay(shiftDayKey(selectedDayKey.value, 1));
  }

  /// Runs the one manual sync policy: pull-to-refresh, Sync now and Retry.
  /// Bluetooth off opens the Today dialog; the request then resumes once when
  /// Bluetooth is on. The entry is claimed before the run is asked for, so a
  /// second pull or tap while it is in flight does nothing.
  Future<void> syncNow() => _manualEntry(fromBanner: false);

  /// Starts the same sync the strip's Sync now button runs.
  Future<void> pullToSync() => syncNow();

  /// True while a sync run is going, so the page can show its progress and a
  /// second pull starts nothing.
  bool get syncRunning => _sync.run.value.isRunning;

  /// Claims the one sync entry. False when a pull, a tap or Retry already
  /// holds it.
  bool _claimSyncEntry() {
    if (_syncEntryBusy) return false;
    _syncEntryBusy = true;
    return true;
  }

  void _releaseSyncEntry() => _syncEntryBusy = false;

  /// How far the page has been pulled down for a sync, in logical pixels.
  final syncPull = 0.0.obs;

  /// Pull depth that arms the release, in logical pixels.
  static const double pullSyncThreshold = 120;

  /// Pull depth before the page shows anything, so a small drag at the top of
  /// the page is not answered.
  static const double pullShowThreshold = 40;

  /// True once a pull is deep enough to draw.
  bool get pullShowing => syncPull.value >= pullShowThreshold;

  /// True once a pull has gone deep enough for a release to sync.
  bool get pullArmed => syncPull.value >= pullSyncThreshold;

  /// Adds to the pull while the finger moves down.
  void addSyncPull(double delta) {
    if (delta <= 0) return;
    syncPull.value = (syncPull.value + delta).clamp(0.0, 160.0);
  }

  /// Drops a pull the finger took back up.
  void cancelSyncPull() => syncPull.value = 0;

  /// Ends a pull: past the threshold it syncs, otherwise the page springs
  /// back. A run already going keeps going and nothing starts twice.
  Future<void> releaseSyncPull() async {
    final pulled = syncPull.value;
    syncPull.value = 0;
    if (pulled < pullSyncThreshold) return;
    await pullToSync();
  }

  /// The header swipe in progress, in logical pixels. Positive drags right,
  /// toward the day before.
  final headerSwipe = 0.0.obs;

  /// Swipe length that changes the day, in logical pixels.
  static const double headerSwipeThreshold = 40;

  void startHeaderSwipe() => headerSwipe.value = 0;

  void moveHeaderSwipe(double delta) => headerSwipe.value += delta;

  /// Ends a header swipe: past the threshold it moves one day, and today has
  /// no day after it.
  Future<void> endHeaderSwipe() async {
    final dx = headerSwipe.value;
    headerSwipe.value = 0;
    if (dx >= headerSwipeThreshold) {
      await showPreviousDay();
    } else if (dx <= -headerSwipeThreshold) {
      await showNextDay();
    }
  }

  /// Retries a stopped sync. The banner uses the shared manual prompt, so a
  /// radio that is off opens the same dialog every other manual entry uses.
  Future<void> retrySync() => _manualEntry(fromBanner: true);

  Future<void> _manualEntry({required bool fromBanner}) async {
    if (!_claimSyncEntry()) return;
    _syncThrew.value = false;
    try {
      final outcome = fromBanner
          ? await runManualSyncPromptingBluetooth(_sync)
          : await _sync.manualSync();
      if (outcome is SyncFailed &&
          outcome.cause == SyncFailureCause.bluetoothOff) {
        bluetoothState.value = BandRadioState.off;
        if (!fromBanner) bluetoothPromptOpen.value = true;
        return;
      }
      if (outcome is SyncFailed &&
          outcome.cause == SyncFailureCause.permissionMissing) {
        bluetoothState.value = BandRadioState.permissionMissing;
      }
      // Only an accepted upload changes the day (a linking-only one can report
      // no stored rows). A failed pull and a run that found nothing new keep
      // the kept day and read no route again.
      if (outcome is SyncAccepted) {
        await load();
      } else {
        await _refreshDeviceFacts();
      }
    } catch (error) {
      // The service logs its own failures; this catch covers one thrown before
      // it published an outcome, so the page still draws its failed state.
      _syncThrew.value = true;
      AppLogger.instance.log('Today sync failed', tag: 'today', error: error);
      await _refreshDeviceFacts();
    } finally {
      _releaseSyncEntry();
    }
  }

  /// True when today has not synced its last night yet and no night is served.
  bool get _waitingForLastNight =>
      isTodaySelected && nightAhead && mainSleep == null;

  /// The served wear segments for today, or null before they arrive or when
  /// the route failed.
  WearSegmentsDay? get wearSegments => wearDay.value;

  /// Worn minutes served for today.
  int? get partialWornMin => wearDay.value?.wornMin;

  /// The scoring floor the server sent, never a hardcoded default.
  int? get partialThresholdMin => wearDay.value?.thresholdMin;

  /// Today's served segments, oldest first.
  List<WearSegment> get partialSegments =>
      wearDay.value?.segments ?? const <WearSegment>[];

  /// Recorded minutes the strap was off or charging before a day is called
  /// partial.
  static const int partialUnwornMin = 30;

  /// True when today is served as partial with worn minutes below the served
  /// threshold and the strap really was off for a while. Early in the day
  /// every day is below the threshold, so that alone says nothing. A day with
  /// no usable minute is empty, not partial.
  bool get showPartialDay {
    if (!isTodaySelected) return false;
    final day = wearDay.value;
    if (day == null || !day.partial) return false;
    final worn = day.wornMin;
    final threshold = day.thresholdMin;
    if (worn == null || threshold == null) return false;
    final span = partialSpanMin;
    if (span == null || span - worn < partialUnwornMin) return false;
    return worn < threshold;
  }

  /// Minutes from the first segment's start to the last segment's end. The
  /// time after it is still on the strap, so nothing is known about it yet.
  int? get partialSpanMin {
    final segments = partialSegments;
    if (segments.isEmpty) return null;
    final start = _clockMinutes(segments.first.start);
    if (start == null) return null;
    final end = _clockMinutes(segments.last.end);
    if (end == null) return null;
    final span = end - start;
    return span < 0 ? 0 : span;
  }

  void showPartialDaySheet() => partialDaySheetOpen.value = true;

  void closePartialDaySheet() => partialDaySheetOpen.value = false;

  /// When the current or last sync run started, else the last successful
  /// fetch, for the stuck-sync `Last tried` line.
  DateTime? get lastTriedAt => _sync.run.value.startedAt ?? lastSyncedAt.value;

  /// How long since the last successful fetch.
  Duration? get sinceLastSync {
    final last = lastSyncedAt.value;
    if (last == null) return null;
    final ago = _now().difference(last);
    return ago.isNegative ? Duration.zero : ago;
  }

  /// The top bar strap chip state, in the order OpenPencil draws them.
  TodayStrapChipState get strapChipState {
    final snapshot = _band.snapshot.value;
    if (snapshot.failure == BandFailure.notPaired) {
      return TodayStrapChipState.noStrapPaired;
    }
    // Nothing connects with the radio off, so a connect attempt that has not
    // wound down yet is not drawn as one.
    final radioOff = bluetoothState.value == BandRadioState.off;
    if (!radioOff &&
        (snapshot.isConnecting || _band.connectPhase.value != null)) {
      return TodayStrapChipState.connecting;
    }
    if (syncRunning) return TodayStrapChipState.syncing;
    // A link already gone is never drawn as connected just because the last
    // snapshot has not caught up with the radio.
    if (radioOff) return TodayStrapChipState.bluetoothOff;
    final failed = syncFailed;
    if (failed == TodaySyncFailure.other) {
      return TodayStrapChipState.syncFailing;
    }
    if (snapshot.isConnected) {
      if (_band.batteryStatus.value?.isCharging ?? false) {
        return TodayStrapChipState.charging;
      }
      final level = batteryPercent.value;
      if (level == null) return TodayStrapChipState.batteryUnknown;
      if (level <= lowBatteryPercent) return TodayStrapChipState.lowBattery;
      return TodayStrapChipState.connected;
    }
    return sinceLastSync == null
        ? TodayStrapChipState.awayNeverSeen
        : TodayStrapChipState.awaySeen;
  }

  /// The live run snapshot: its phase, the kind being read and the confirmed
  /// pages and bytes. Today, Strap and Sync details all read this one value.
  SyncRunSnapshot get syncRun => _sync.run.value;

  /// How far the current run has got, 0 to 100.
  int get syncProgressPct => _sync.run.value.progressPct;

  /// Dots under the syncing card.
  static const int syncDotCount = sync_kinds.syncDotCount;

  /// Filled leading dots of [syncDotCount]: the run's kind position of its
  /// total, the same rule the Strap card uses. An upload reads nothing more
  /// from the strap, so every dot is filled.
  int get syncDots {
    final run = _sync.run.value;
    if (run.isUploading) return syncDotCount;
    return sync_kinds.syncDotsFor(run.kindPosition, run.kindTotal);
  }

  /// Why the last run failed, or null when it did not. A strap that could not
  /// be reached is outOfRange; every other failure is other. A run that threw
  /// before the service published an outcome is other too. A refusal because
  /// Bluetooth is off is not a failed sync: the header chip says so alone.
  /// Neither is an upload held by the upload choices.
  TodaySyncFailure? get syncFailed {
    final outcome = _sync.run.value.outcome;
    if (outcome is! SyncFailed) {
      return _syncThrew.value ? TodaySyncFailure.other : null;
    }
    // A waiting upload did not fail.
    if (outcome.isWaiting || outcome.cause == SyncFailureCause.bluetoothOff) {
      return null;
    }
    final failure = _band.snapshot.value.failure;
    if (failure == BandFailure.unreachable || failure == BandFailure.linkLost) {
      return TodaySyncFailure.outOfRange;
    }
    return TodaySyncFailure.other;
  }

  void dismissBluetoothPrompt() {
    bluetoothPromptOpen.value = false;
    _sync.cancelManualResume();
  }

  /// Asks the phone to turn Bluetooth on; the sync runs once the radio
  /// reports ready.
  Future<void> turnBluetoothOn() async {
    bluetoothPromptOpen.value = false;
    await _sync.turnBluetoothOnAndSync();
  }

  /// Opens the existing Bluetooth dialog on a cold start, or again when the
  /// radio goes off while the page is open ([again]), so the page never reads
  /// as connected or offers only a pull.
  Future<void> _showBluetoothNoticeIfOff({bool again = false}) async {
    if (bluetoothState.value != BandRadioState.off ||
        (_bluetoothNoticeShown && !again)) {
      return;
    }
    try {
      if (!await _auth.hasKey() || !await _auth.hasMac()) return;
    } catch (error) {
      AppLogger.instance.log(
        'Today strap identity read failed',
        tag: 'today',
        error: error,
      );
      return;
    }
    if (_closed || bluetoothState.value != BandRadioState.off) return;
    _bluetoothNoticeShown = true;
    bluetoothPromptOpen.value = true;
  }

  void _listenToBluetooth() {
    if (_radio != null) return;
    try {
      _radio = _band.bluetoothChanges.listen(
        (state) {
          final before = bluetoothState.value;
          _radioEvents++;
          bluetoothState.value = state;
          // The radio went off while the page is open: say so with the same
          // dialog, even after an earlier dismissal.
          if (state == BandRadioState.off &&
              before != null &&
              before != BandRadioState.off) {
            unawaited(_showBluetoothNoticeIfOff(again: true));
          }
          // The sync policy arms the requested run; the dialog steps aside.
          if (state == BandRadioState.ready && bluetoothPromptOpen.value) {
            bluetoothPromptOpen.value = false;
          }
        },
        onError: (Object error) {
          AppLogger.instance.log(
            'Today Bluetooth stream failed',
            tag: 'today',
            error: error,
          );
        },
      );
    } catch (error) {
      AppLogger.instance.log(
        'Today Bluetooth listen failed',
        tag: 'today',
        error: error,
      );
    }
  }

  TodayVitalRead _vital(
    TodayVital vital,
    double? value,
    String? signalId, {
    int decimals = 0,
    bool signed = false,
  }) {
    if (value == null) {
      return TodayVitalRead(vital: vital, status: TodayVitalStatus.missing);
    }
    final signal = signalId == null ? null : normal.value?.signal(signalId);
    final status = signal == null || !signal.hasBand
        ? TodayVitalStatus.within
        : value < signal.low!
        ? TodayVitalStatus.low
        : value > signal.high!
        ? TodayVitalStatus.high
        : TodayVitalStatus.within;
    return TodayVitalRead(
      vital: vital,
      value: _formatNumber(value, decimals: decimals, signed: signed),
      status: status,
    );
  }

  static String _formatNumber(
    double value, {
    required int decimals,
    bool signed = false,
  }) {
    final text = value.toStringAsFixed(decimals);
    return signed && value >= 0 ? '+$text' : text;
  }

  /// Marks a parallel read that is awaited after other reads as handled, so
  /// an early failure is not reported as unhandled while the page waits on
  /// the read before it.
  static void _settleLater(Future<Object?> future) {
    unawaited(future.then((_) {}, onError: (Object _) {}));
  }

  /// Reads the day's three parts. A closed day answers from its saved copy; a
  /// part that fails keeps the saved one instead of blanking the page. A live
  /// read replaces the saved day only once every part is confirmed.
  Future<DayBundle> _fetchBundle(String dayKey, int generation) async {
    final finalDay = isFinalDayKey(dayKey, now: _now());
    final savedDay = await _cache.read(dayKey);
    final saved = savedDay?.bundle;
    // A closed day answers from its copy only when the copy was saved after
    // the day closed and nothing marked it stale; a mid-day snapshot or a
    // stale copy is read again and stays as the offline fallback.
    if (finalDay && savedDay != null && savedDay.isFinalFor(dayKey)) {
      return savedDay.bundle;
    }
    // A reply served from the phone succeeds like a server one. Its save time
    // is announced, even when a later network reply clears the flag again.
    var savedReply = false;
    final savedReplies = _connectivity.savedCopyAt.listen((at) {
      if (at != null) savedReply = true;
    });
    final dayRead = _readPart(() => _metrics.fetchDay(dayKey));
    final sleepRead = _readPart(() => _sleep.fetchDay(dayKey));
    final activitiesRead = _readPart(() => _activities.fetchDay(dayKey));
    final day = await dayRead;
    final sleep = await sleepRead;
    final activities = await activitiesRead;
    unawaited(savedReplies.cancel());
    final confirmed =
        !savedReply &&
        !offline &&
        day.error == null &&
        sleep.error == null &&
        activities.error == null;
    if (generation == _generation) _missedServer = !confirmed;
    // A signed-out phone needs a sign-in, not a day to paper over.
    for (final error in [day.error, sleep.error, activities.error]) {
      if (error is ApiException &&
          error.type == ApiFailureType.unauthorized) {
        throw error;
      }
    }
    if (day.error != null && sleep.error != null && activities.error != null) {
      if (saved == null) throw day.error!;
      return saved;
    }
    _logBundleFailure('day', day.error);
    _logBundleFailure('sleep', sleep.error);
    _logBundleFailure('activities', activities.error);
    final bundle = DayBundle(
      day: day.error == null ? day.value : saved?.day,
      sleep: sleep.error == null ? sleep.value : saved?.sleep,
      activities: activities.error == null
          ? activities.value!
          : saved?.activities ?? const [],
    );
    // A newer load owns the page; a late older response never overwrites the
    // saved copy. A part that failed or came from a saved reply is not written
    // as if it were confirmed.
    if (confirmed && generation == _generation) {
      await _cache.write(dayKey, bundle, savedAt: _now());
    }
    return bundle;
  }

  /// One part of a day bundle: its value, or the error that stopped it.
  Future<({T? value, Object? error})> _readPart<T>(
    Future<T> Function() read,
  ) async {
    try {
      return (value: await read(), error: null);
    } catch (error) {
      return (value: null, error: error);
    }
  }

  void _logBundleFailure(String part, Object? error) {
    if (error == null) return;
    AppLogger.instance.log('Today $part failed', tag: 'today', error: error);
  }

  /// The history read: the one window every daily-metrics history reader
  /// shares, so identical requests share one GET. The dots and bars use the
  /// newest days of it.
  Future<List<DayMetric>> _fetchRange(String dayKey) => _metrics.fetchRange(
    from: DailyMetricsService.historyFrom(dayKey),
    to: dayKey,
  );

  /// Reads the sleep plan. A failure logs and leaves the morning layout all
  /// day; the page keeps its own state.
  Future<SleepPlan?> _fetchPlan() async {
    try {
      return await _sleep.fetchPlan();
    } catch (error) {
      AppLogger.instance.log('Today plan failed', tag: 'today', error: error);
      return null;
    }
  }

  /// The phone's own strap facts, read without a health request. A failed or
  /// empty run still moves the last sync time and the battery.
  Future<
    ({
      int? battery,
      DateTime? lastSynced,
      String? newestSaved,
      BandRadioState? bluetooth,
      int radioEvents,
    })
  >
  _readDeviceFacts() async {
    // Counted before the reads start: an event that lands while they run is
    // newer than the radio state they return.
    final radioEvents = _radioEvents;
    final values = await Future.wait<Object?>([
      _readBattery(),
      _readLastSyncedAt(),
      _readNewestSavedDay(),
      _readBluetoothState(),
    ]);
    return (
      battery: values[0] as int?,
      lastSynced: values[1] as DateTime?,
      newestSaved: values[2] as String?,
      bluetooth: values[3] as BandRadioState?,
      radioEvents: radioEvents,
    );
  }

  void _applyDeviceFacts(
    ({
      int? battery,
      DateTime? lastSynced,
      String? newestSaved,
      BandRadioState? bluetooth,
      int radioEvents,
    })
    facts,
  ) {
    batteryPercent.value = _band.batteryStatus.value?.level ?? facts.battery;
    lastSyncedAt.value = facts.lastSynced;
    newestSavedDayKey.value = facts.newestSaved;
    // The radio stream is the newest word on the radio. A read that began
    // before one of its events, or that failed, leaves its state alone.
    final radio = facts.bluetooth;
    if (radio != null && facts.radioEvents == _radioEvents) {
      bluetoothState.value = radio;
    }
  }

  Future<void> _refreshDeviceFacts() async {
    final generation = _generation;
    final facts = await _readDeviceFacts();
    if (generation != _generation) return;
    _applyDeviceFacts(facts);
    await _showBluetoothNoticeIfOff();
  }

  Future<int?> _readBattery() async {
    try {
      return await _auth.readBattery();
    } catch (_) {
      return null;
    }
  }

  /// The last sync the server confirmed. The fetch time saved after every
  /// attempt is not it: a fetch whose upload failed is not a good sync.
  Future<DateTime?> _readLastSyncedAt() async => _sync.lastSyncDone.value;

  Future<String?> _readNewestSavedDay() async {
    try {
      return await _cache.newestDayKey();
    } catch (_) {
      return null;
    }
  }

  Future<BandRadioState?> _readBluetoothState() async {
    try {
      return await _band.bluetoothState();
    } catch (_) {
      return null;
    }
  }

  static String _formatDay(String dayKey, DateFormat format) {
    try {
      return format.format(dayKeyToDate(dayKey));
    } on FormatException {
      return dayKey;
    }
  }

  static DateTime _monthOf(DateTime date) =>
      DateTime.utc(date.year, date.month);

  static DateTime _safeDate(String dayKey) =>
      _validDayKey(dayKey) != null ? dayKeyToDate(dayKey) : DateTime.utc(2000);

  static String? _validDayKey(String? dayKey) {
    if (dayKey == null) return null;
    try {
      dayKeyToDate(dayKey);
      return dayKey;
    } on FormatException {
      return null;
    }
  }
}
