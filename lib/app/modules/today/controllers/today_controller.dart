import 'dart:async';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/models/verdict.dart';
import 'package:heliolytics/app/data/models/your_normal.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/daily_bundle_cache_storage.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/modules/recovery/controllers/recovery_controller.dart';

/// The Today page states Pen draws (`today/today`).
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
}

/// The body card's own load: Pen draws it loading (16) and failed (17) while
/// the rest of the page is loaded.
enum TodayBodyStatus { loading, ready, failed }

/// The five overnight vitals in the order Pen draws them.
enum TodayVital { hrv, rhr, temp, breath, spo2 }

/// One vital's standing against the user's own usual band.
enum TodayVitalStatus { missing, low, high, within }

/// The body card caption: a missing value wins over an off value.
enum TodayBodySummary { allNormal, off, missing }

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

/// Today: the selected day's recovery, sleep, load, body, stress and
/// activities, plus the phone's strap state for the top bar.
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
       _now = now ?? DateTime.now {
    final start = _validDayKey(initialDayKey) ?? todayDayKey(now: _now());
    selectedDayKey = start.obs;
    calendarMonth = _monthOf(dayKeyToDate(start)).obs;
  }

  /// The hand note slot this row reads from the notes route.
  static const String noteSlot = 'today.today';

  /// The 29 dots: the 28 days before the shown day plus the shown day.
  static const int dotCount = 29;

  /// The stress strip's bars, ending at the latest reading's hour.
  static const int stressBarCount = 14;

  /// The days the load bars cover, the selected day last.
  static const int loadDayCount = 7;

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
  final DateTime Function() _now;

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
  bool _syncOnRadioReady = false;
  int _generation = 0;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  @override
  void onClose() {
    _generation++;
    unawaited(_radio?.cancel());
    super.onClose();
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
    _settleLater(bands);
    _settleLater(range);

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
  /// day's emptiness, staleness and past selection, then the body card's own
  /// load, then the recovery, sleep, body and activity states, and last the
  /// verdict's morning variant.
  TodayPageState get state {
    if (status.value == LoadStatus.loading) return TodayPageState.loading;
    if (calendarOpen.value) return TodayPageState.calendarSheet;
    if (bluetoothPromptOpen.value) return TodayPageState.bluetoothOff;
    if (apiMissing.value) return TodayPageState.cloudApiNotSet;
    if (status.value == LoadStatus.failed ||
        status.value == LoadStatus.notConfigured) {
      return TodayPageState.failedToLoad;
    }
    if (!hasDayData) return TodayPageState.noDataForDay;
    if (isStale) return TodayPageState.stale;
    if (!isTodaySelected) return TodayPageState.pastDaySelected;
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

  /// True when the selected day is the local today.
  bool get isTodaySelected => selectedDayKey.value == todayKey;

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

  /// Syncs when Bluetooth is on; otherwise opens the Bluetooth dialog.
  Future<void> syncNow() async {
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
    try {
      await _sync.connect();
    } catch (error) {
      AppLogger.instance.log('Today sync failed', tag: 'today', error: error);
    }
    await load();
  }

  void _listenToBluetooth() {
    if (_radio != null) return;
    try {
      _radio = _band.bluetoothChanges.listen(
        (state) {
          bluetoothState.value = state;
          if (state == BandRadioState.ready && _syncOnRadioReady) {
            _syncOnRadioReady = false;
            unawaited(_runSync());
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
