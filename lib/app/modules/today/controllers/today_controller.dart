import 'dart:async';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/app/data/models/activity_detail.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/energy.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/recovery_time.dart';
import 'package:heliolytics/app/data/models/regularity_day.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/sleep_plan.dart';
import 'package:heliolytics/app/data/models/today_layout.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/models/steps.dart';
import 'package:heliolytics/app/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/models/verdict.dart';
import 'package:heliolytics/app/data/models/week_summary.dart';
import 'package:heliolytics/app/data/models/your_normal.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/daily_bundle_cache_storage.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/energy_service.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/recovery_time_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/health/steps_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/data/services/health/week_summary_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/storage/today_layout_storage.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/modules/recovery/controllers/recovery_controller.dart';

/// The Today page states Pen draws (`today/today`, `today/evening` and
/// `today/today-edges`).
enum TodayPageState {
  goodMorning,
  offMorning,
  moderate,
  loading,
  failedToLoad,
  cloudApiNotSet,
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
}

/// The Evening layout's two Pen states (`today/evening`).
enum TodayEveningPhase { windDownSoon, windDownNow }

/// The body card's own load: Pen draws it loading (16) and failed (17) while
/// the rest of the page is loaded.
enum TodayBodyStatus { loading, ready, failed }

/// The five overnight vitals in the order Pen draws them.
enum TodayVital { hrv, rhr, temp, breath, spo2 }

/// One vital's standing against the user's own usual band.
enum TodayVitalStatus { missing, low, high, within }

/// The body card caption: a missing value wins over an off value.
enum TodayBodySummary { allNormal, off, missing }

/// Why a pull to sync stopped: the strap could not be reached, or another
/// failure. The view picks its copy from it.
enum TodaySyncFailure { outOfRange, other }

/// One body card cell: the vital, its number as Pen writes it and where it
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

/// The moment the Today hero draws (`today/moments`). [TodayController.moment]
/// picks the first match in this declaration order.
enum TodayMoment { during, after, workout, night, waking, midday, evening }

/// The live workout the during moment draws. Ticket 091 feeds this from
/// WorkoutRecorderService; until that service exists
/// [TodayController.liveWorkout] stays null and the moment is never `during`.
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

/// The sport the user usually records, from the last 30 days of activities,
/// and the clock time it usually starts.
class TodayUsualWorkout {
  const TodayUsualWorkout({
    required this.name,
    required this.startMin,
    this.sport,
    this.lastAt,
  });

  /// The sport's name as the server writes it.
  final String name;

  /// The median start time, minutes after local midnight.
  final int startMin;

  /// The catalog sport behind it, when the sport id is known.
  final Sport? sport;

  /// The most recent start instant for that sport.
  final DateTime? lastAt;

  /// `17:45`.
  String get startClock {
    final hour = (startMin ~/ 60).toString().padLeft(2, '0');
    final minute = (startMin % 60).toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}

/// Today: the selected day's recovery, sleep, load, body, stress and
/// activities, the phone's strap state for the top bar, and the Evening
/// countdown from the sleep plan.
class TodayController extends GetxController {
  TodayController({
    required DailyMetricsService metrics,
    required SleepService sleep,
    required ActivitiesService activities,
    required YourNormalService normal,
    required NotesService notes,
    required TrendsService trends,
    required AuthKeyStorage auth,
    required BandSessionService band,
    required SyncOrchestratorService sync,
    required DailyBundleCacheStorage cache,
    required ApiConfigStorage config,
    required ConnectivityState connectivity,
    required WindDownReminderStorage reminder,
    required TodayLayoutStorage layout,
    required EnergyService energy,
    required StepsService dailySteps,
    required RecoveryTimeService recovery,
    required WeekSummaryService week,
    required HealthMetricsService health,
    required LiveHrService liveHr,
    required WorkoutRecorderService recorder,
    String? initialDayKey,
    DateTime Function()? now,
  }) : _metrics = metrics,
       _sleep = sleep,
       _activities = activities,
       _normal = normal,
       _notes = notes,
       _trends = trends,
       _auth = auth,
       _band = band,
       _sync = sync,
       _cache = cache,
       _config = config,
       _connectivity = connectivity,
       _reminder = reminder,
       _layout = layout,
       _energy = energy,
       _dailySteps = dailySteps,
       _recovery = recovery,
       _week = week,
       _health = health,
       _liveHr = liveHr,
       _recorder = recorder,
       _now = now ?? DateTime.now {
    final start = _validDayKey(initialDayKey) ?? todayDayKey(now: _now());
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

  /// The days the load bars cover, the selected day last.
  static const int loadDayCount = 7;

  /// The workout moment opens this many minutes either side of the usual
  /// start.
  static const int workoutWindowMin = 30;

  /// The after moment needs the heart rate this many bpm over resting.
  static const int afterHrRise = 20;

  /// The night moment starts at this local minute, or at midnight.
  static const int nightStartMin = 21 * 60;

  /// The night moment needs the planned asleep-by time this close, or nearer.
  static const int nightPlanLeadMax = 60;

  /// The waking moment runs from 05:00 to 12:00 local.
  static const int wakingStartMin = 5 * 60;
  static const int wakingEndMin = 12 * 60;

  /// The midday moment runs to 17:00 local; the evening moment takes over.
  static const int middayEndMin = 17 * 60;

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
  final YourNormalService _normal;
  final NotesService _notes;
  final TrendsService _trends;
  final AuthKeyStorage _auth;
  final BandSessionService _band;
  final SyncOrchestratorService _sync;
  final DailyBundleCacheStorage _cache;
  final ApiConfigStorage _config;
  final ConnectivityState _connectivity;
  final WindDownReminderStorage _reminder;
  final TodayLayoutStorage _layout;
  final EnergyService _energy;
  final StepsService _dailySteps;
  final RecoveryTimeService _recovery;
  final WeekSummaryService _week;
  final HealthMetricsService _health;
  final LiveHrService _liveHr;
  final WorkoutRecorderService _recorder;
  final DateTime Function() _now;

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

  /// The moment's energy battery for the loaded day.
  final Rxn<EnergyDay> energyDay = Rxn<EnergyDay>();

  /// The day's steps by hour, its goal and the usual count by now.
  final Rxn<StepsDay> stepsDay = Rxn<StepsDay>();

  /// The recovery the newest workout still needs.
  final Rxn<RecoveryTime> recoveryTime = Rxn<RecoveryTime>();

  /// The week the Your week row draws.
  final Rxn<WeekSummary> weekSummary = Rxn<WeekSummary>();

  /// The 30-night usual sleep onset and wake the night moment writes.
  final Rxn<RegularityDay> regularity = Rxn<RegularityDay>();

  /// The heart rate screen's day summary; its `value` is the latest reading.
  final Rxn<MetricDaySummary> heartRateDay = Rxn<MetricDaySummary>();

  /// The last 30 days of activities, read for the usual sport.
  final RxList<ActivityMetric> recentActivities = <ActivityMetric>[].obs;

  /// The newest workout's detail, for its zones and end heart rate.
  final Rxn<ActivityDetail> lastWorkoutDetail = Rxn<ActivityDetail>();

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

  /// True when no Cloud API is configured; read from the stored config only.
  final RxBool apiMissing = false.obs;

  /// True while the page draws a saved copy because the phone cannot reach
  /// the server.
  bool get offline => _connectivity.offline.value;

  final RxBool calendarOpen = false.obs;
  final RxBool bluetoothPromptOpen = false.obs;
  final Rx<BandRadioState?> bluetoothState = Rx<BandRadioState?>(null);

  StreamSubscription<BandRadioState>? _radio;
  Timer? _clockTimer;
  bool _syncOnRadioReady = false;
  int _generation = 0;

  /// True from the moment a sync entry claims it until its run ends. A pull,
  /// a button tap and Retry share it, so only one Bluetooth read and one run
  /// start.
  bool _syncEntryBusy = false;

  /// True when the last run threw instead of publishing an outcome, so the
  /// page still shows its failed state.
  bool _syncThrew = false;

  @override
  void onInit() {
    super.onInit();
    _startClock();
    unawaited(load());
  }

  @override
  void onClose() {
    _generation++;
    _clockTimer?.cancel();
    _clockTimer = null;
    unawaited(_radio?.cancel());
    super.onClose();
  }

  /// Re-reads the clock every minute so the Evening layout starts and ends
  /// on time while the page stays open.
  void _startClock() {
    clock.value = _now();
    _clockTimer ??= Timer.periodic(const Duration(minutes: 1), (_) {
      clock.value = _now();
    });
  }

  /// Reads the loaded day and everything its cards draw, in parallel. The
  /// body card and the hand note fail on their own; every other failure shows
  /// the page's failed state.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    bodyStatus.value = TodayBodyStatus.loading;
    day.value = null;
    sleep.value = null;
    activities.clear();
    normal.value = null;
    dayNotes.value = null;
    stressDay.value = null;
    energyDay.value = null;
    stepsDay.value = null;
    recoveryTime.value = null;
    weekSummary.value = null;
    regularity.value = null;
    heartRateDay.value = null;
    lastWorkoutDetail.value = null;
    recentActivities.clear();
    // The plan is not cleared: the Evening layout stays up while the new
    // read runs, so a reload does not flash the morning layout.
    history.clear();

    _listenToBluetooth();

    final device = await Future.wait<Object?>([
      _readApiMissing(),
      _readBattery(),
      _readLastSyncedAt(),
      _readNewestSavedDay(),
      _readBluetoothState(),
    ]);
    if (generation != _generation) return;
    apiMissing.value = device[0]! as bool;
    batteryPercent.value = device[1] as int?;
    lastSyncedAt.value = device[2] as DateTime?;
    newestSavedDayKey.value = device[3] as String?;
    bluetoothState.value = device[4] as BandRadioState?;

    final target = dataDayKey;
    // With no Cloud API there is nothing to ask: the day and the days around
    // it come from the phone's saved copies only.
    final online = !apiMissing.value;
    final notes = online ? _fetchNotes(target) : Future<DayNotes?>.value();
    final bands = online ? _fetchNormal(target) : Future<YourNormal?>.value();
    final range = online ? _fetchRange(target) : _fetchSavedRange(target);
    final bundle = _fetchBundle(target);
    final stress = online
        ? _fetchStress(target, generation)
        : Future<void>.value();
    final planRead = online ? _fetchPlan() : Future<SleepPlan?>.value();
    final momentReads = online
        ? _loadMoments(target, generation)
        : Future<void>.value();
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
    try {
      loaded = await bundle;
      status.value = LoadStatus.ready;
    } on ApiException catch (error) {
      status.value = error.type == ApiFailureType.notConfigured
          ? LoadStatus.notConfigured
          : LoadStatus.failed;
    } catch (error) {
      AppLogger.instance.log('Today day failed', tag: 'today', error: error);
      status.value = LoadStatus.failed;
    }
    if (generation != _generation) return;

    loadedDayKey.value = target;
    if (loaded != null) {
      day.value = loaded.day;
      sleep.value = loaded.sleep;
      activities.assignAll(
        [...loaded.activities]
          ..sort((a, b) => a.startedAt.compareTo(b.startedAt)),
      );
    }
    final detailRead = online
        ? _loadWorkoutDetail(generation)
        : Future<void>.value();

    try {
      final days = await range;
      if (generation != _generation) return;
      if (status.value == LoadStatus.ready) history.assignAll(days);
    } catch (error) {
      AppLogger.instance.log(
        'Today history failed',
        tag: 'today',
        error: error,
      );
    }

    try {
      normal.value = await bands;
      bodyStatus.value = TodayBodyStatus.ready;
    } catch (error) {
      AppLogger.instance.log('Today body failed', tag: 'today', error: error);
      bodyStatus.value = TodayBodyStatus.failed;
    }

    dayNotes.value = await notes;
    await stress;
    await planRead;
    await momentReads;
    await detailRead;
  }

  /// Loads only the body card again after its own failure.
  Future<void> retryBody() async {
    bodyStatus.value = TodayBodyStatus.loading;
    normal.value = null;
    try {
      normal.value = await _fetchNormal(displayedDayKey);
      bodyStatus.value = TodayBodyStatus.ready;
    } catch (error) {
      AppLogger.instance.log(
        'Today body retry failed',
        tag: 'today',
        error: error,
      );
      bodyStatus.value = TodayBodyStatus.failed;
    }
  }

  /// The page state Pen names, from the loaded data. Priority: the page's own
  /// load, then the two overlays, then the config and failed states, then the
  /// phone banners (in the Evening the offline notice carries the saved plan
  /// and draws before the day's emptiness; the morning one carries Retry),
  /// then the day's emptiness, then staleness, then the low battery banner,
  /// then the past selection, then the clock's Evening layout, then the body
  /// card's own load, then the recovery, sleep, body and activity states, and
  /// last the verdict's morning variant.
  TodayPageState get state => _state(edges: true);

  /// The page under the phone banners: the same list without the offline and
  /// low battery notices, so the view can draw what the banner sits over.
  TodayPageState get baseState => _state(edges: false);

  TodayPageState _state({required bool edges}) {
    if (status.value == LoadStatus.loading) return TodayPageState.loading;
    if (calendarOpen.value) return TodayPageState.calendarSheet;
    if (bluetoothPromptOpen.value) return TodayPageState.bluetoothOff;
    if (apiMissing.value) return TodayPageState.cloudApiNotSet;
    if (status.value == LoadStatus.failed ||
        status.value == LoadStatus.notConfigured) {
      return TodayPageState.failedToLoad;
    }
    // The Evening keeps the saved plan on the phone even when the day is not
    // there, so its offline notice draws before the day's emptiness.
    if (edges && offline && isEvening) return TodayPageState.offline;
    if (!hasDayData) return TodayPageState.noDataForDay;
    if (edges && offline) return TodayPageState.offline;
    if (isStale) return TodayPageState.stale;
    if (edges && batteryLow) return TodayPageState.batteryLow;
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

  /// The Evening state Pen names, null while the morning layout applies.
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

  /// The clock time the wind down starts, `22:10` in Pen.
  String? get windDownTime => plan.value?.windDownTime;

  /// The lights-out time the plan computes, `22:45` in Pen.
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

  /// The moment the hero draws. The ticket's 2026-12-12 rule picks the first
  /// match in this order: during, after, workout, night, waking, midday,
  /// evening.
  TodayMoment get moment {
    if (liveWorkout != null) return TodayMoment.during;
    if (isAfterWorkout) return TodayMoment.after;
    if (isWorkoutWindow) return TodayMoment.workout;
    if (isNightMoment) return TodayMoment.night;
    final minutes = _wallMinutes;
    if (minutes >= wakingStartMin && minutes < wakingEndMin) {
      return TodayMoment.waking;
    }
    if (minutes >= wakingEndMin && minutes < middayEndMin) {
      return TodayMoment.midday;
    }
    return TodayMoment.evening;
  }

  /// The hand note the moment hero carries, from its own notes slot.
  String? get momentNote => dayNotes.value?.text('today.moments.${moment.name}');

  /// The hand note the check-in card carries, shared by all its states.
  String? get checkInNote => dayNotes.value?.text('today.check-in');

  /// The strap's newest sample, whether fresh or stale.
  int? get liveHrBpm => _liveHr.state.value.bpm;

  /// The current heart rate: the live sample when the strap has one, else the
  /// day's latest recorded minute.
  int? get currentHr =>
      _liveHr.state.value.bpm ?? heartRateDay.value?.value?.round();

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

  /// The end heart rate of the newest workout.
  int? get lastWorkoutEndHr => lastWorkout?.maxHr;

  /// True when the heart rate is at least [afterHrRise] over resting and
  /// still under the workout's end value.
  bool get isAfterWorkout {
    final hr = currentHr;
    final end = lastWorkoutEndHr;
    final resting = day.value?.restingHr?.round();
    if (hr == null || end == null || resting == null) return false;
    return hr >= resting + afterHrRise && hr < end;
  }

  /// The sport recorded most often in the last 30 days, with its median start
  /// time and the newest start instant.
  TodayUsualWorkout? get usualWorkout {
    final workouts = [
      for (final activity in recentActivities)
        if (activity.kind == ActivityKind.workout) activity,
    ];
    if (workouts.isEmpty) return null;

    String keyOf(ActivityMetric activity) =>
        activity.sportId ?? 'type:${activity.sportType}';
    final counts = <String, int>{};
    for (final workout in workouts) {
      counts.update(keyOf(workout), (n) => n + 1, ifAbsent: () => 1);
    }
    var usualKey = keyOf(workouts.first);
    var usualCount = 0;
    for (final entry in counts.entries) {
      if (entry.value > usualCount) {
        usualKey = entry.key;
        usualCount = entry.value;
      }
    }

    final usual = [
      for (final workout in workouts)
        if (keyOf(workout) == usualKey) workout,
    ];
    final minutes = [
      for (final workout in usual)
        istWallClock(workout.startedAt).hour * 60 +
            istWallClock(workout.startedAt).minute,
    ]..sort();
    usual.sort((a, b) => a.startedAt.compareTo(b.startedAt));
    final sport = usual.first.sport;
    return TodayUsualWorkout(
      name: usual.first.title,
      startMin: minutes[minutes.length ~/ 2],
      sport: sport,
      lastAt: usual.last.startedAt,
    );
  }

  /// True within [workoutWindowMin] of the usual start, with a Push or Train
  /// verdict and the last workout recovered.
  bool get isWorkoutWindow {
    final usual = usualWorkout;
    final verdict = day.value?.verdict;
    if (usual == null || recoveryTime.value?.recovered != true) return false;
    if (verdict != Verdict.push && verdict != Verdict.train) return false;
    final gap = (_wallMinutes - usual.startMin).abs();
    return gap <= workoutWindowMin ||
        _dayMinutes - gap <= workoutWindowMin;
  }

  /// True from 21:00 with the plan's asleep-by 0 to 60 minutes away, and from
  /// midnight to 05:00.
  bool get isNightMoment {
    final minutes = _wallMinutes;
    if (minutes < wakingStartMin) return true;
    final bedtime = plan.value?.bedtimeMin;
    if (minutes < nightStartMin || bedtime == null) return false;
    final away = (bedtime - minutes) % _dayMinutes;
    return away <= nightPlanLeadMax;
  }

  /// The energy battery's current share.
  int? get energyNow => energyDay.value?.now;

  /// The parts the battery came back with and went out on.
  int? get energyRecharged => energyDay.value?.recharged;
  int? get energyDrained => energyDay.value?.drained;
  int? get energySleepRecharge => energyDay.value?.rechargeSplit?.sleep;
  int? get energyRunDrain => energyDay.value?.drainSplit?.movement;

  /// The steps the day's last workout is expected to add.
  int? get workoutProjectionSteps => energyDay.value?.workoutProjection?.steps;

  /// The user's own steps goal and the usual count at this time of day.
  int? get stepsGoal => stepsDay.value?.goal;
  int? get usualStepsByNow => stepsDay.value?.usualByNow;

  /// True when the day's steps reached the user's goal.
  bool get stepGoalMet {
    final goal = stepsGoal;
    final total = steps;
    return goal != null && total != null && total >= goal;
  }

  /// True when the day is ahead of the user's usual count by now.
  bool get stepsAheadOfUsual {
    final usual = usualStepsByNow;
    final total = steps;
    return usual != null && total != null && total > usual;
  }

  /// Whole minutes until the plan's lights out, wrapping past midnight.
  int? get minutesToBedtime {
    final bedtime = plan.value?.bedtimeMin;
    if (bedtime == null) return null;
    return (bedtime - _wallMinutes) % _dayMinutes;
  }

  /// The usual sleep onset and wake the regularity route serves.
  String? get usualBed => regularity.value?.usual?.onset;
  String? get usualWake => regularity.value?.usual?.wake;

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

  /// The zone the newest workout spent most of its time in, 1 to 5.
  int? get lastWorkoutTopZone {
    final zones = lastWorkoutDetail.value?.zones;
    if (zones == null || zones.isEmpty) return null;
    int? top;
    var topSec = 0;
    for (final zone in zones) {
      if (zone.sec > topSec) {
        topSec = zone.sec;
        top = zone.zone;
      }
    }
    return top;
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

  /// One `trainingLoad` per day ending on the shown day, the shown day last.
  List<double?> get loadBars {
    final byKey = {for (final entry in history) entry.dayKey: entry};
    final end = displayedDayKey;
    return [
      for (var index = loadDayCount - 1; index >= 0; index--)
        byKey[shiftDayKey(end, -index)]?.trainingLoad,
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

  /// Syncs when Bluetooth is on; otherwise opens the Bluetooth dialog. The
  /// entry is claimed before the radio is asked, so a second pull, a button
  /// tap or Retry while it is in flight does nothing.
  Future<void> syncNow() async {
    if (!_claimSyncEntry()) return;
    try {
      BandRadioState? radio;
      try {
        radio = await _band.bluetoothState();
      } catch (error) {
        AppLogger.instance.log(
          'Today Bluetooth read failed',
          tag: 'today',
          error: error,
        );
      }
      bluetoothState.value = radio;
      if (radio == BandRadioState.off) {
        bluetoothPromptOpen.value = true;
        return;
      }
      await _runSync();
    } finally {
      _releaseSyncEntry();
    }
  }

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
  static const double pullSyncThreshold = 56;

  /// True once a pull has gone deep enough for a release to sync.
  bool get pullArmed => syncPull.value >= pullSyncThreshold;

  /// Adds to the pull while the finger moves down.
  void addSyncPull(double delta) {
    if (delta <= 0) return;
    syncPull.value = (syncPull.value + delta).clamp(0.0, 120.0);
  }

  /// Ends a pull: past the threshold it syncs, otherwise the page springs
  /// back. A run already going keeps going and nothing starts twice.
  Future<void> releaseSyncPull() async {
    final pulled = syncPull.value;
    syncPull.value = 0;
    if (pulled < pullSyncThreshold || syncRunning) return;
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

  /// Retries a stopped sync through the same entry.
  Future<void> retrySync() => syncNow();

  /// How far the current run has got, 0 to 100.
  int get syncProgressPct => _sync.run.value.progressPct;

  /// Dots Pen fills of the ten under the syncing card, one per ten per cent.
  static const int syncDotCount = 10;

  /// Filled dots of [syncDotCount] for the current progress.
  int get syncDots =>
      (syncProgressPct ~/ 10).clamp(0, syncDotCount);

  /// Why the last run failed, or null when it did not. A strap that could not
  /// be reached is outOfRange; every other failure is other. A run that threw
  /// before the service published an outcome is other too.
  TodaySyncFailure? get syncFailed {
    final outcome = _sync.run.value.outcome;
    if (outcome is! SyncFailed) {
      return _syncThrew ? TodaySyncFailure.other : null;
    }
    final failure = _band.snapshot.value.failure;
    if (failure == BandFailure.unreachable || failure == BandFailure.linkLost) {
      return TodaySyncFailure.outOfRange;
    }
    return TodaySyncFailure.other;
  }

  void dismissBluetoothPrompt() => bluetoothPromptOpen.value = false;

  /// Asks the phone to turn Bluetooth on. The change arrives on
  /// [BandSessionService.bluetoothChanges], and the sync starts then.
  Future<void> turnBluetoothOn() async {
    bluetoothPromptOpen.value = false;
    _syncOnRadioReady = true;
    try {
      await _band.turnBluetoothOn();
    } catch (error) {
      _syncOnRadioReady = false;
      AppLogger.instance.log(
        'Today Bluetooth turn on failed',
        tag: 'today',
        error: error,
      );
    }
  }

  Future<void> _runSync() async {
    _syncThrew = false;
    try {
      await _sync.connect();
    } catch (error) {
      // The service logs its own failures; this catch covers one thrown before
      // it published an outcome, so the page still draws its failed state.
      _syncThrew = true;
      AppLogger.instance.log('Today sync failed', tag: 'today', error: error);
    }
    await load();
  }

  /// Starts the sync the radio's ready signal asked for, through the same
  /// single entry as a pull and the button.
  Future<void> _runSyncWhenReady() async {
    if (!_claimSyncEntry()) return;
    try {
      await _runSync();
    } finally {
      _releaseSyncEntry();
    }
  }

  void _listenToBluetooth() {
    if (_radio != null) return;
    try {
      _radio = _band.bluetoothChanges.listen(
        (state) {
          bluetoothState.value = state;
          if (state == BandRadioState.ready && _syncOnRadioReady) {
            _syncOnRadioReady = false;
            unawaited(_runSyncWhenReady());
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

  Future<DayBundle> _fetchBundle(String dayKey) async {
    final finalDay = isFinalDayKey(dayKey, now: _now());
    if (finalDay || apiMissing.value) {
      final cached = await _cache.read(dayKey);
      if (cached != null) return cached;
      // No Cloud API and nothing saved for the day: the page has no data to
      // draw and shows the banner over the no-data layout.
      if (apiMissing.value) return const DayBundle();
    }
    final responses = await Future.wait<Object?>([
      _metrics.fetchDay(dayKey),
      _sleep.fetchDay(dayKey),
      _activities.fetchDay(dayKey),
    ], eagerError: true);
    final bundle = DayBundle(
      day: responses[0] as DayMetric?,
      sleep: responses[1] as SleepDay?,
      activities: responses[2] as List<ActivityMetric>,
    );
    if (finalDay) await _cache.write(dayKey, bundle);
    return bundle;
  }

  Future<List<DayMetric>> _fetchRange(String dayKey) => _metrics.fetchRange(
    from: shiftDayKey(dayKey, -(dotCount - 1)),
    to: dayKey,
  );

  /// The saved days' metrics for the dot grid and the load bars, read from the
  /// phone when no Cloud API is configured.
  Future<List<DayMetric>> _fetchSavedRange(String dayKey) async {
    final saved = await Future.wait([
      for (var index = 0; index < dotCount; index++)
        _cache.read(shiftDayKey(dayKey, -index)),
    ]);
    return [
      for (final bundle in saved.reversed)
        if (bundle?.day != null) bundle!.day!,
    ];
  }

  Future<YourNormal?> _fetchNormal(String dayKey) => _normal.fetchDay(dayKey);

  /// Reads the energy, steps, recovery time, week, regularity, heart rate and
  /// recent activity data the moment hero draws. Each read lands on its own;
  /// a failure leaves that value null and never fails the page.
  Future<void> _loadMoments(String dayKey, int generation) async {
    Future<void> read<T>(
      Future<T> Function() fetch,
      void Function(T value) apply,
      String label,
    ) async {
      try {
        final value = await fetch();
        if (generation != _generation) return;
        apply(value);
      } catch (error) {
        AppLogger.instance.log('Today $label failed', tag: 'today', error: error);
      }
    }

    await Future.wait([
      read(() => _energy.fetchDay(dayKey), (v) => energyDay.value = v, 'energy'),
      read(
        () => _dailySteps.fetchDay(dayKey),
        (v) => stepsDay.value = v,
        'steps',
      ),
      read(
        () => _recovery.fetchDay(dayKey),
        (v) => recoveryTime.value = v,
        'recovery time',
      ),
      read(
        () => _week.fetchWeek(_weekStartFor(dayKey)),
        (v) => weekSummary.value = v,
        'week',
      ),
      read(
        () => _health.fetchRegularity(dayKey),
        (v) => regularity.value = v,
        'regularity',
      ),
      read(
        () => _trends.heartRateDay(dayKey),
        (v) => heartRateDay.value = v,
        'heart rate',
      ),
      read(
        () => _activities.fetchRange(shiftDayKey(dayKey, -29), dayKey),
        (v) => recentActivities.assignAll(v),
        'recent activities',
      ),
    ]);
  }

  /// Reads the newest workout's detail for its zones and split times.
  Future<void> _loadWorkoutDetail(int generation) async {
    final workout = lastWorkout;
    final id = workout?.id;
    if (id == null) return;
    try {
      final detail = await _activities.fetchDetail(id);
      if (generation != _generation) return;
      lastWorkoutDetail.value = detail;
    } catch (error) {
      AppLogger.instance.log(
        'Today workout detail failed',
        tag: 'today',
        error: error,
      );
    }
  }

  /// The Monday that starts [dayKey]'s week.
  String _weekStartFor(String dayKey) {
    final date = dayKeyToDate(dayKey);
    return dayKeyFor(date.subtract(Duration(days: date.weekday - 1)));
  }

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

  /// Reads the day's hourly stress for the strip. A failure keeps the page
  /// loaded and draws the strip's bars empty.
  Future<void> _fetchStress(String dayKey, int generation) async {
    try {
      final summary = await _trends.stressDay(dayKey);
      if (generation != _generation) return;
      stressDay.value = summary;
    } catch (error) {
      if (generation != _generation) return;
      AppLogger.instance.log('Today stress failed', tag: 'today', error: error);
      stressDay.value = null;
    }
  }

  Future<DayNotes?> _fetchNotes(String dayKey) async {
    try {
      return await _notes.fetchDay(dayKey);
    } catch (error) {
      AppLogger.instance.log('Today notes failed', tag: 'today', error: error);
      return null;
    }
  }

  Future<bool> _readApiMissing() async {
    try {
      return !await _config.isConfigured();
    } catch (_) {
      return false;
    }
  }

  Future<int?> _readBattery() async {
    try {
      return await _auth.readBattery();
    } catch (_) {
      return null;
    }
  }

  Future<DateTime?> _readLastSyncedAt() async {
    try {
      return await _auth.readLastFetchAt();
    } catch (_) {
      return null;
    }
  }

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
