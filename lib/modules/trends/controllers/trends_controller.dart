import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/utils/stress_zones.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/trend_bands.dart';
import 'package:heliolytics/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/data/models/year_trend.dart';
import 'package:heliolytics/data/models/your_normal.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/data/services/health/your_normal_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';

/// The metric rows this module owns.
enum TrendsMetric {
  recovery,
  sleep,
  stress,
  hrv,
  rhr,
  heartRate,
  spo2,
  breath,
  temp,
  load,
  calories,
  avgHr,
  efficiency,
  sleepHrs,
  inBed;

  /// The id the year trend route knows this metric by, or null when the server
  /// serves no year trend for it.
  String? get yearMetricId => switch (this) {
    recovery => 'readiness',
    sleep => 'sleepScore',
    stress => 'stressAvg',
    hrv => 'hrv',
    rhr => 'restingHr',
    _ => null,
  };

  /// Whether the Y range exists for this metric.
  bool get hasYear => yearMetricId != null;

  /// The metric a link names. Accepts this enum's names and the old health
  /// page ids from MetricCatalog. Null means the link named an unknown metric.
  static TrendsMetric? fromLinkId(String? id) => switch (id) {
    'recovery' || 'readiness' => recovery,
    'sleep' => sleep,
    'stress' => stress,
    'hrv' => hrv,
    'rhr' || 'restingHr' || 'resting_hr' => rhr,
    'hr' || 'heartRate' || 'continuous_hr' || 'heart_rate' => heartRate,
    'spo2' => spo2,
    'breath' ||
    'resp_rate' ||
    'respiratoryRate' ||
    'respiratory_rate' => breath,
    'temp' || 'temperature' => temp,
    'load' => load,
    'calories' => calories,
    'avgHr' || 'avg_hr' => avgHr,
    'efficiency' || 'sleep_efficiency' => efficiency,
    'sleepHrs' || 'sleep_hours' => sleepHrs,
    'inBed' || 'time_in_bed' => inBed,
    _ => null,
  };
}

/// The OpenPencil state the screen shows, derived from the selection, the load state
/// and the loaded data.
///
/// The year frame (Recovery, Sleep, Stress, HRV and RHR) has its own five
/// states, named after its OpenPencil frames: [year] (0 Y view),
/// [sparseYear] (1 sparse year),
/// [yearLoading] (2 loading), [yearFailed] (3 failed) and
/// [yearOffline] (4 offline).
enum TrendsScreenState {
  recoveryDay,
  recoveryWeek,
  recoveryMonth,
  recoverySixMonths,
  year,
  sparseYear,
  yearLoading,
  yearFailed,
  yearOffline,
  sleepDay,
  sleepWeek,
  sleepMonth,
  sleepSixMonths,
  sleepStagesPartial,
  stressDay,
  stressWeek,
  stressMonth,
  stressSixMonths,
  hrvDay,
  hrvWeek,
  hrvMonth,
  hrvSixMonths,
  hrvInfoSheet,
  rhrDay,
  rhrWeek,
  rhrMonth,
  rhrSixMonths,
  heartRateDay,
  heartRateTrendUnavailable,
  spo2Day,
  spo2Week,
  spo2Month,
  spo2SixMonths,
  breathDay,
  breathWeek,
  breathMonth,
  breathSixMonths,
  tempDay,
  tempWeek,
  tempMonth,
  tempSixMonths,
  loadDay,
  loadWeek,
  loadMonth,
  loadSixMonths,
  caloriesDay,
  caloriesWeek,
  caloriesMonth,
  caloriesSixMonths,
  avgHrDay,
  avgHrDisabled,
  efficiencyDay,
  efficiencyDisabled,
  sleepHrsDay,
  sleepHrsWeek,
  sleepHrsMonth,
  sleepHrsSixMonths,
  inBedDay,
  inBedWeek,
  inBedMonth,
  inBedSixMonths,
  sdnnRmssd,
  sdnnSelected,
  sdnnNoData,
  sdnnWeek,
  noDayData,
  dayNoReading,
  daySummaryOnly,
  seriesError,
  trendLoading,
  trendError,
  trendEmpty,
  unknownMetric,
  loading,
  failed,
}

/// The pill beside the day on the shared Trends frames.
///
/// It compares the day's metric with the user's usual band. HRV reads higher
/// as good, resting heart rate reads lower as good. A missing band or day
/// value gives no pill.
enum MetricPill { good, normal, low, high }

/// Controller for Trends · Recovery, Sleep and Stress.
///
/// It owns the selection, the load state and the loaded numbers. Labels,
/// units, notes and other OpenPencil copy live in the views.
class TrendsController extends GetxController {
  TrendsController(
    this._service, {
    required NotesService notes,
    required TodayDayKeyService dayKeys,
    this.initialMetric,
    this.initialDay,
    this.initialPeriod,
    YourNormalService? normal,
    ConnectivityState? connectivity,
    SyncOrchestratorService? sync,
  }) : _notes = notes,
       _normal = normal,
       _connectivity = connectivity,
       _sync = sync,
       _dayKeys = dayKeys {
    _lastToday = _dayKeys.today.value;
    dayKey.value = (initialDay == null || initialDay!.isEmpty)
        ? _lastToday
        : initialDay!;
  }

  final TrendsService _service;
  final NotesService _notes;
  final YourNormalService? _normal;
  final ConnectivityState? _connectivity;
  final SyncOrchestratorService? _sync;
  final TodayDayKeyService _dayKeys;

  /// Today when the page last looked; a page on that day follows it to the
  /// next.
  late String _lastToday;
  Worker? _newDay;

  /// Keep the visited tab current even when an upload ends on another tab.
  Worker? _uploaded;

  /// The metric name a link asked for, if it named one.
  final String? initialMetric;

  /// The day a link asked the frame to end on, if it named one.
  final String? initialDay;
  final TrendPeriod? initialPeriod;

  final metric = TrendsMetric.recovery.obs;
  final period = TrendPeriod.day.obs;
  final dayKey = ''.obs;
  final status = LoadStatus.loading.obs;

  /// The W, M and 6M request's own state. A trend failure leaves the page
  /// ready and shows only the trend card's error.
  final trendStatus = LoadStatus.ready.obs;

  /// Whether the link named a metric the app does not have.
  final unknownMetric = false.obs;

  /// The raw id a link named when the app has no such metric, drawn on the
  /// unknown-metric frame's pill.
  final unknownLinkName = RxnString();

  final recoveryDay = Rxn<RecoveryDaySummary>();
  final recoveryTrend = Rxn<RecoveryTrendSummary>();

  /// The year frame: 52 weekly averages and today's value of the selected
  /// metric.
  final yearSummary = Rxn<YearTrendSummary>();

  /// The year route's own status, kept apart from [status] so a year request
  /// never blanks the other rows' data.
  final yearStatus = LoadStatus.loading.obs;

  /// The day the year frame ends on once the chart has paged back, as a day
  /// key; null is the latest year, which the server ends on today.
  final yearTo = RxnString();
  final sleepDay = Rxn<SleepDaySummary>();
  final sleepTrend = Rxn<SleepTrendSummary>();
  final stressDay = Rxn<StressDaySummary>();
  final stressTrend = Rxn<StressTrendSummary>();

  final hrvDay = Rxn<MetricDaySummary>();
  final hrvTrend = Rxn<MetricTrendSummary>();
  final rhrDay = Rxn<MetricDaySummary>();
  final rhrTrend = Rxn<MetricTrendSummary>();
  final heartRateDay = Rxn<MetricDaySummary>();
  final spo2Day = Rxn<MetricDaySummary>();
  final spo2Trend = Rxn<MetricTrendSummary>();
  final breathDay = Rxn<MetricDaySummary>();
  final breathTrend = Rxn<MetricTrendSummary>();
  final sdnn = Rxn<SdnnSummary>();

  final tempDay = Rxn<TempDaySummary>();
  final tempTrend = Rxn<MetricTrendSummary>();
  final loadDay = Rxn<LoadDaySummary>();
  final loadTrend = Rxn<MetricTrendSummary>();
  final caloriesDay = Rxn<CaloriesDaySummary>();
  final caloriesTrend = Rxn<MetricTrendSummary>();
  final avgHrDay = Rxn<AvgHrDaySummary>();
  final efficiencyDay = Rxn<SleepMetricDaySummary>();
  final sleepHrsDay = Rxn<SleepMetricDaySummary>();
  final sleepHrsTrend = Rxn<MetricTrendSummary>();
  final inBedDay = Rxn<SleepMetricDaySummary>();
  final inBedTrend = Rxn<MetricTrendSummary>();

  /// The user's own usual ranges for the selected day, when the server
  /// served them. A missing range never fails the page.
  final yourNormal = Rxn<YourNormal>();

  /// The server's handwritten note lines for the selected day.
  final dayNotes = Rxn<DayNotes>();

  /// The HRV row's two measures. The pills appear once the measures row is
  /// opened from the HRV chip.
  final hrvMeasure = HrvMeasure.rmssd.obs;
  final measuresVisible = false.obs;

  /// The HRV info sheet, drawn over the day frame.
  final infoSheet = false.obs;

  int _request = 0;

  bool get isToday => dayKey.value == _dayKeys.today.value;

  @override
  void onInit() {
    super.onInit();
    _newDay = ever<String>(_dayKeys.today, _onNewDay);
    final sync = _sync;
    if (sync != null) _uploaded = ever<SyncRunSnapshot>(sync.run, _onSyncRun);
    final requested = initialMetric;
    if (requested != null && requested.isNotEmpty) {
      final resolved = TrendsMetric.fromLinkId(requested);
      if (resolved == null) {
        unknownLinkName.value = requested;
        unknownMetric.value = true;
        return;
      }
      metric.value = resolved;
      final requestedPeriod = initialPeriod;
      if (requestedPeriod != null &&
          (requestedPeriod != TrendPeriod.year || resolved.hasYear)) {
        period.value = requestedPeriod;
      }
    }
    load();
  }

  @override
  void onClose() {
    _newDay?.dispose();
    _uploaded?.dispose();
    super.onClose();
  }

  /// A run that uploaded new data moves what every frame reads, so the page
  /// reads it again. A run with nothing new leaves the page as it is.
  void _onSyncRun(SyncRunSnapshot run) {
    if (!run.hasEnded || run.outcome is! SyncAccepted) return;
    if (!unknownMetric.value) unawaited(load());
  }

  /// A new IST day: a page on the old today moves to the new one and reloads;
  /// a page on a past day stays on it.
  void _onNewDay(String newToday) {
    final followedToday = dayKey.value == _lastToday;
    _lastToday = newToday;
    if (!followedToday) return;
    dayKey.value = newToday;
    if (!unknownMetric.value) unawaited(load());
  }

  /// Leaves the unknown-metric state for the default Day frame.
  Future<void> backToTrends() async {
    unknownMetric.value = false;
    unknownLinkName.value = null;
    metric.value = TrendsMetric.recovery;
    period.value = TrendPeriod.day;
    yearTo.value = null;
    await load();
  }

  /// Applies a link from another screen: the day, the metric, or both, read in
  /// one request.
  ///
  /// An id the app does not know opens the unknown-metric frame on that day,
  /// the same way [initialMetric] does at start-up. A link with no metric only
  /// moves the day.
  Future<void> openLink({
    String? metricId,
    String? dayKey,
    TrendPeriod? requestedPeriod,
  }) async {
    var dayChanged = false;
    if (dayKey != null && dayKey.isNotEmpty && dayKey != this.dayKey.value) {
      this.dayKey.value = dayKey;
      dayChanged = true;
    }
    if (metricId == null || metricId.isEmpty) {
      if (dayChanged) {
        yearTo.value = null;
        await load();
      }
      return;
    }
    final resolved = TrendsMetric.fromLinkId(metricId);
    if (resolved == null) {
      unknownLinkName.value = metricId;
      unknownMetric.value = true;
      return;
    }
    unknownLinkName.value = null;
    final metricChanged = unknownMetric.value || metric.value != resolved;
    unknownMetric.value = false;
    if (metricChanged) {
      metric.value = resolved;
      infoSheet.value = false;
      if (period.value == TrendPeriod.year && !resolved.hasYear) {
        period.value = TrendPeriod.day;
      }
    }
    if (requestedPeriod != null) {
      infoSheet.value = false;
      if (requestedPeriod != period.value &&
          (requestedPeriod != TrendPeriod.year || resolved.hasYear)) {
        await selectPeriod(requestedPeriod);
        return;
      }
    }
    if (metricChanged || dayChanged) {
      yearTo.value = null;
      await load();
    }
  }

  Future<void> load() async {
    final request = ++_request;
    final selectedMetric = metric.value;
    final selectedPeriod = period.value;
    final selectedDay = dayKey.value;
    final loadsTrend =
        selectedPeriod != TrendPeriod.day &&
        selectedPeriod != TrendPeriod.year &&
        selectedMetric != TrendsMetric.heartRate &&
        selectedMetric != TrendsMetric.avgHr &&
        selectedMetric != TrendsMetric.efficiency;
    if (loadsTrend) {
      status.value = LoadStatus.ready;
      trendStatus.value = LoadStatus.loading;
    } else {
      status.value = LoadStatus.loading;
      trendStatus.value = LoadStatus.ready;
    }
    final notes = _readNotes(selectedDay);
    final wantsNormal =
        selectedMetric == TrendsMetric.hrv ||
        selectedMetric == TrendsMetric.rhr;
    if (wantsNormal) yourNormal.value = null;
    final normalFuture = wantsNormal ? _loadNormal(selectedDay) : null;
    final isYear = selectedPeriod == TrendPeriod.year && selectedMetric.hasYear;
    if (isYear) yearSummary.value = null;
    try {
      switch (selectedMetric) {
        case _ when isYear:
          yearStatus.value = LoadStatus.loading;
          final pagedTo = yearTo.value ?? (isToday ? null : selectedDay);
          final id = selectedMetric.yearMetricId!;
          final now = dayKeyToDate(selectedDay);
          final data = pagedTo == null
              ? await _service.metricYear(id, now: now)
              : await _service.metricYear(id, now: now, to: pagedTo);
          if (request != _request) return;
          yearSummary.value = data;
          yearStatus.value = LoadStatus.ready;
        case TrendsMetric.recovery:
          if (selectedPeriod == TrendPeriod.day) {
            final data = await _service.recoveryDay(selectedDay);
            if (request != _request) return;
            recoveryDay.value = data;
            recoveryTrend.value = null;
          } else {
            final data = await _service.recoveryTrend(
              dayKey: selectedDay,
              period: selectedPeriod,
            );
            if (request != _request) return;
            recoveryTrend.value = data;
            recoveryDay.value = null;
          }
        case TrendsMetric.sleep:
          if (selectedPeriod == TrendPeriod.day) {
            final data = await _service.sleepDay(selectedDay);
            if (request != _request) return;
            sleepDay.value = data;
            sleepTrend.value = null;
          } else {
            final data = await _service.sleepTrend(
              dayKey: selectedDay,
              period: selectedPeriod,
            );
            if (request != _request) return;
            sleepTrend.value = data;
            sleepDay.value = null;
          }
        case TrendsMetric.stress:
          if (selectedPeriod == TrendPeriod.day) {
            final data = await _service.stressDay(selectedDay);
            if (request != _request) return;
            stressDay.value = data;
            stressTrend.value = null;
          } else {
            final data = await _service.stressTrend(
              dayKey: selectedDay,
              period: selectedPeriod,
            );
            if (request != _request) return;
            stressTrend.value = data;
            stressDay.value = null;
          }
        case TrendsMetric.hrv:
          if (selectedPeriod == TrendPeriod.day) {
            final data = await _service.hrvDay(selectedDay);
            if (request != _request) return;
            hrvDay.value = data;
            hrvTrend.value = null;
            sdnn.value = null;
          } else {
            final data = await _service.hrvTrend(
              dayKey: selectedDay,
              period: selectedPeriod,
            );
            if (request != _request) return;
            hrvTrend.value = data;
            hrvDay.value = null;
            final sdnnRead =
                selectedPeriod == TrendPeriod.week ||
                    selectedPeriod == TrendPeriod.month
                ? await _service.sdnn(
                    dayKey: selectedDay,
                    period: selectedPeriod,
                  )
                : null;
            if (request != _request) return;
            sdnn.value = sdnnRead;
          }
        case TrendsMetric.rhr:
          if (selectedPeriod == TrendPeriod.day) {
            final data = await _service.rhrDay(selectedDay);
            if (request != _request) return;
            rhrDay.value = data;
            rhrTrend.value = null;
          } else {
            final data = await _service.rhrTrend(
              dayKey: selectedDay,
              period: selectedPeriod,
            );
            if (request != _request) return;
            rhrTrend.value = data;
            rhrDay.value = null;
          }
        case TrendsMetric.heartRate:
          {
            final data = await _service.heartRateDay(selectedDay);
            if (request != _request) return;
            heartRateDay.value = data;
          }
        case TrendsMetric.spo2:
          if (selectedPeriod == TrendPeriod.day) {
            final data = await _service.spo2Day(selectedDay);
            if (request != _request) return;
            spo2Day.value = data;
            spo2Trend.value = null;
          } else {
            final data = await _service.spo2Trend(
              dayKey: selectedDay,
              period: selectedPeriod,
            );
            if (request != _request) return;
            spo2Trend.value = data;
            spo2Day.value = null;
          }
        case TrendsMetric.breath:
          if (selectedPeriod == TrendPeriod.day) {
            final data = await _service.breathDay(selectedDay);
            if (request != _request) return;
            breathDay.value = data;
            breathTrend.value = null;
          } else {
            final data = await _service.breathTrend(
              dayKey: selectedDay,
              period: selectedPeriod,
            );
            if (request != _request) return;
            breathTrend.value = data;
            breathDay.value = null;
          }
        case TrendsMetric.temp:
          if (selectedPeriod == TrendPeriod.day) {
            final data = await _service.tempDay(selectedDay);
            if (request != _request) return;
            tempDay.value = data;
            tempTrend.value = null;
          } else {
            final data = await _service.tempTrend(
              dayKey: selectedDay,
              period: selectedPeriod,
            );
            if (request != _request) return;
            tempTrend.value = data;
            tempDay.value = null;
          }
        case TrendsMetric.load:
          if (selectedPeriod == TrendPeriod.day) {
            final data = await _service.loadDay(selectedDay);
            if (request != _request) return;
            loadDay.value = data;
            loadTrend.value = null;
          } else {
            final data = await _service.loadTrend(
              dayKey: selectedDay,
              period: selectedPeriod,
            );
            if (request != _request) return;
            loadTrend.value = data;
            loadDay.value = null;
          }
        case TrendsMetric.calories:
          if (selectedPeriod == TrendPeriod.day) {
            final data = await _service.caloriesDay(selectedDay);
            if (request != _request) return;
            caloriesDay.value = data;
            caloriesTrend.value = null;
          } else {
            final data = await _service.caloriesTrend(
              dayKey: selectedDay,
              period: selectedPeriod,
            );
            if (request != _request) return;
            caloriesTrend.value = data;
            caloriesDay.value = null;
          }
        case TrendsMetric.avgHr:
          {
            final data = await _service.avgHrDay(selectedDay);
            if (request != _request) return;
            avgHrDay.value = data;
          }
        case TrendsMetric.efficiency:
          {
            final data = await _service.efficiencyDay(selectedDay);
            if (request != _request) return;
            efficiencyDay.value = data;
          }
        case TrendsMetric.sleepHrs:
          if (selectedPeriod == TrendPeriod.day) {
            final data = await _service.sleepHrsDay(selectedDay);
            if (request != _request) return;
            sleepHrsDay.value = data;
            sleepHrsTrend.value = null;
          } else {
            final data = await _service.sleepHrsTrend(
              dayKey: selectedDay,
              period: selectedPeriod,
            );
            if (request != _request) return;
            sleepHrsTrend.value = data;
            sleepHrsDay.value = null;
          }
        case TrendsMetric.inBed:
          if (selectedPeriod == TrendPeriod.day) {
            final data = await _service.inBedDay(selectedDay);
            if (request != _request) return;
            inBedDay.value = data;
            inBedTrend.value = null;
          } else {
            final data = await _service.inBedTrend(
              dayKey: selectedDay,
              period: selectedPeriod,
            );
            if (request != _request) return;
            inBedTrend.value = data;
            inBedDay.value = null;
          }
      }
      if (normalFuture != null) {
        final normal = await normalFuture;
        if (request != _request) return;
        yourNormal.value = normal;
      }
      if (request != _request) return;
      if (loadsTrend) trendStatus.value = LoadStatus.ready;
      status.value = LoadStatus.ready;
    } catch (_) {
      if (request == _request) {
        if (isYear) {
          status.value = LoadStatus.failed;
          yearStatus.value = LoadStatus.failed;
        } else if (loadsTrend) {
          trendStatus.value = LoadStatus.failed;
        } else {
          status.value = LoadStatus.failed;
        }
      }
    }
    await notes;
  }

  Future<void> retry() => load();

  /// Reads the page again only when its last read failed.
  void retryFailed() {
    if (status.value == LoadStatus.failed ||
        trendStatus.value == LoadStatus.failed) {
      unawaited(load());
    }
  }

  /// The server's hand note for [row] in the selected period, or null when it
  /// has none for that day.
  String? noteFor(String row) {
    final periodKey = switch (period.value) {
      TrendPeriod.day => 'day',
      TrendPeriod.week => 'w',
      TrendPeriod.month => 'm',
      TrendPeriod.sixMonths => '6m',
      TrendPeriod.year => 'y',
    };
    return dayNotes.value?.text('trends.$row.$periodKey');
  }

  /// Reads the user's usual ranges for [dayKey]. Any failure is logged and
  /// left as no range, since the page must not depend on it.
  Future<YourNormal?> _loadNormal(String dayKey) async {
    final service = _normal;
    if (service == null) return null;
    try {
      return await service.fetchDay(dayKey);
    } catch (error) {
      AppLogger.instance.log(
        'Your normal ranges failed to load',
        tag: 'trends',
        error: error,
      );
      return null;
    }
  }

  /// Reads the day's hand notes. Any failure is logged and left as no note,
  /// since the page must not depend on them.
  Future<void> _readNotes(String dayKey) async {
    final request = _request;
    dayNotes.value = null;
    try {
      final read = await _notes.fetchDay(dayKey);
      if (request != _request) return;
      dayNotes.value = read;
    } catch (error) {
      AppLogger.instance.log(
        'Trends notes failed',
        tag: 'trends',
        error: error,
      );
    }
  }

  // Your usual bands.

  double? get hrvBandLow => yourNormal.value?.signal('hrv')?.low;
  double? get hrvBandHigh => yourNormal.value?.signal('hrv')?.high;
  double? get rhrBandLow => yourNormal.value?.signal('rhr')?.low;
  double? get rhrBandHigh => yourNormal.value?.signal('rhr')?.high;

  String get hrvRangeText {
    final low = hrvBandLow;
    final high = hrvBandHigh;
    if (low == null || high == null) return '—';
    return '${low.round()}–${high.round()} ms';
  }

  Future<void> selectMetric(TrendsMetric value) async {
    if (metric.value == value) return;
    metric.value = value;
    yearTo.value = null;
    infoSheet.value = false;
    if (period.value == TrendPeriod.year && !value.hasYear) {
      period.value = TrendPeriod.day;
    }
    await load();
  }

  Future<void> selectPeriod(TrendPeriod value) async {
    if (period.value == value) return;
    if (value == TrendPeriod.year && !metric.value.hasYear) return;
    period.value = value;
    yearTo.value = null;
    if (metric.value == TrendsMetric.hrv && measuresVisible.value) {
      if (value == TrendPeriod.week) {
        hrvMeasure.value = HrvMeasure.sdnn;
      } else if (value == TrendPeriod.day ||
          value == TrendPeriod.sixMonths ||
          value == TrendPeriod.year) {
        measuresVisible.value = false;
        hrvMeasure.value = HrvMeasure.rmssd;
      }
    }
    await load();
  }

  /// Opens or closes the HRV measures row. The HRV chip's second tap is the
  /// entry, since the OpenPencil draws no separate control.
  Future<void> toggleHrvMeasures() async {
    if (metric.value != TrendsMetric.hrv) return;
    if (measuresVisible.value) {
      measuresVisible.value = false;
      hrvMeasure.value = HrvMeasure.rmssd;
      if (period.value == TrendPeriod.week) period.value = TrendPeriod.month;
    } else {
      measuresVisible.value = true;
      if (period.value != TrendPeriod.week &&
          period.value != TrendPeriod.month) {
        period.value = TrendPeriod.month;
      }
    }
    await load();
  }

  Future<void> selectHrvMeasure(HrvMeasure value) async {
    if (hrvMeasure.value == value) return;
    measuresVisible.value = true;
    if (value == HrvMeasure.sdnn) {
      if (period.value != TrendPeriod.week &&
          period.value != TrendPeriod.month) {
        period.value = TrendPeriod.month;
      }
    } else if (period.value == TrendPeriod.week) {
      period.value = TrendPeriod.month;
    }
    hrvMeasure.value = value;
    await load();
  }

  /// Whether the selection has an info sheet to open: only the HRV Day frame
  /// does today.
  bool get hasInfoSheet =>
      metric.value == TrendsMetric.hrv && period.value == TrendPeriod.day;

  void showInfoSheet() {
    if (hasInfoSheet) infoSheet.value = true;
  }

  void hideInfoSheet() => infoSheet.value = false;

  Future<void> previousDay() => selectDay(shiftDayKey(dayKey.value, -1));

  /// Moves the page one day forward. Today has no next day, so it stays.
  Future<void> nextDay() async {
    if (isToday) return;
    await selectDay(shiftDayKey(dayKey.value, 1));
  }

  Future<void> selectDay(String value) async {
    if (dayKey.value == value) return;
    dayKey.value = value;
    yearTo.value = null;
    await load();
  }

  /// Whether the selection is the year frame: Y on a metric the server serves a
  /// year trend for.
  bool get isYearFrame =>
      period.value == TrendPeriod.year && metric.value.hasYear;

  /// The frame to draw, decided in this order: unknown metric, the year frame
  /// (its own status and copy), page loading or error, info sheet,
  /// the shared day state, the trend request's state, then the metric's own
  /// frame.
  TrendsScreenState get screenState {
    if (unknownMetric.value) return TrendsScreenState.unknownMetric;
    if (isYearFrame) {
      switch (yearStatus.value) {
        case LoadStatus.loading:
          return TrendsScreenState.yearLoading;
        case LoadStatus.failed:
          return TrendsScreenState.yearFailed;
        case LoadStatus.ready:
          break;
      }
      if (connectivityOffline) return TrendsScreenState.yearOffline;
      return yearSparse ? TrendsScreenState.sparseYear : TrendsScreenState.year;
    }
    switch (status.value) {
      case LoadStatus.loading:
        return TrendsScreenState.loading;
      case LoadStatus.failed:
        return TrendsScreenState.failed;
      case LoadStatus.ready:
        break;
    }
    if (infoSheet.value && period.value == TrendPeriod.day) {
      return TrendsScreenState.hrvInfoSheet;
    }
    if (period.value == TrendPeriod.day) {
      final shared = _sharedDayState;
      if (shared != null) return shared;
    } else if (_loadsTrend) {
      switch (trendStatus.value) {
        case LoadStatus.loading:
          return TrendsScreenState.trendLoading;
        case LoadStatus.failed:
          return TrendsScreenState.trendError;
        case LoadStatus.ready:
          break;
      }
      if (!_trendHasData) return TrendsScreenState.trendEmpty;
    }
    switch (metric.value) {
      case TrendsMetric.recovery:
        return switch (period.value) {
          TrendPeriod.day => TrendsScreenState.recoveryDay,
          TrendPeriod.week => TrendsScreenState.recoveryWeek,
          TrendPeriod.month => TrendsScreenState.recoveryMonth,
          TrendPeriod.sixMonths => TrendsScreenState.recoverySixMonths,
          TrendPeriod.year => TrendsScreenState.year,
        };
      case TrendsMetric.sleep:
        if (period.value == TrendPeriod.day) {
          return sleepDay.value?.stagesTruncated ?? false
              ? TrendsScreenState.sleepStagesPartial
              : TrendsScreenState.sleepDay;
        }
        return switch (period.value) {
          TrendPeriod.day => TrendsScreenState.sleepDay,
          TrendPeriod.week => TrendsScreenState.sleepWeek,
          TrendPeriod.month => TrendsScreenState.sleepMonth,
          TrendPeriod.sixMonths => TrendsScreenState.sleepSixMonths,
          TrendPeriod.year => TrendsScreenState.year,
        };
      case TrendsMetric.stress:
        return switch (period.value) {
          TrendPeriod.day => TrendsScreenState.stressDay,
          TrendPeriod.week => TrendsScreenState.stressWeek,
          TrendPeriod.month => TrendsScreenState.stressMonth,
          TrendPeriod.sixMonths => TrendsScreenState.stressSixMonths,
          TrendPeriod.year => TrendsScreenState.year,
        };
      case TrendsMetric.hrv:
        if (measuresVisible.value) {
          if (hrvMeasure.value == HrvMeasure.rmssd) {
            return TrendsScreenState.sdnnRmssd;
          }
          final data = sdnn.value;
          if (data == null || !data.hasSummary) {
            return TrendsScreenState.sdnnNoData;
          }
          return period.value == TrendPeriod.week
              ? TrendsScreenState.sdnnWeek
              : TrendsScreenState.sdnnSelected;
        }
        return switch (period.value) {
          TrendPeriod.day => TrendsScreenState.hrvDay,
          TrendPeriod.week => TrendsScreenState.hrvWeek,
          TrendPeriod.month => TrendsScreenState.hrvMonth,
          TrendPeriod.sixMonths => TrendsScreenState.hrvSixMonths,
          TrendPeriod.year => TrendsScreenState.year,
        };
      case TrendsMetric.rhr:
        return switch (period.value) {
          TrendPeriod.day => TrendsScreenState.rhrDay,
          TrendPeriod.week => TrendsScreenState.rhrWeek,
          TrendPeriod.month => TrendsScreenState.rhrMonth,
          TrendPeriod.sixMonths => TrendsScreenState.rhrSixMonths,
          TrendPeriod.year => TrendsScreenState.year,
        };
      case TrendsMetric.heartRate:
        return period.value == TrendPeriod.day
            ? TrendsScreenState.heartRateDay
            : TrendsScreenState.heartRateTrendUnavailable;
      case TrendsMetric.spo2:
        return switch (period.value) {
          TrendPeriod.day => TrendsScreenState.spo2Day,
          TrendPeriod.week => TrendsScreenState.spo2Week,
          TrendPeriod.month => TrendsScreenState.spo2Month,
          TrendPeriod.sixMonths => TrendsScreenState.spo2SixMonths,
          TrendPeriod.year => TrendsScreenState.spo2SixMonths,
        };
      case TrendsMetric.breath:
        return switch (period.value) {
          TrendPeriod.day => TrendsScreenState.breathDay,
          TrendPeriod.week => TrendsScreenState.breathWeek,
          TrendPeriod.month => TrendsScreenState.breathMonth,
          TrendPeriod.sixMonths => TrendsScreenState.breathSixMonths,
          TrendPeriod.year => TrendsScreenState.breathSixMonths,
        };
      case TrendsMetric.temp:
        return switch (period.value) {
          TrendPeriod.day => TrendsScreenState.tempDay,
          TrendPeriod.week => TrendsScreenState.tempWeek,
          TrendPeriod.month => TrendsScreenState.tempMonth,
          TrendPeriod.sixMonths => TrendsScreenState.tempSixMonths,
          TrendPeriod.year => TrendsScreenState.tempSixMonths,
        };
      case TrendsMetric.load:
        return switch (period.value) {
          TrendPeriod.day => TrendsScreenState.loadDay,
          TrendPeriod.week => TrendsScreenState.loadWeek,
          TrendPeriod.month => TrendsScreenState.loadMonth,
          TrendPeriod.sixMonths => TrendsScreenState.loadSixMonths,
          TrendPeriod.year => TrendsScreenState.loadSixMonths,
        };
      case TrendsMetric.calories:
        return switch (period.value) {
          TrendPeriod.day => TrendsScreenState.caloriesDay,
          TrendPeriod.week => TrendsScreenState.caloriesWeek,
          TrendPeriod.month => TrendsScreenState.caloriesMonth,
          TrendPeriod.sixMonths => TrendsScreenState.caloriesSixMonths,
          TrendPeriod.year => TrendsScreenState.caloriesSixMonths,
        };
      case TrendsMetric.avgHr:
        return period.value == TrendPeriod.day
            ? TrendsScreenState.avgHrDay
            : TrendsScreenState.avgHrDisabled;
      case TrendsMetric.efficiency:
        return period.value == TrendPeriod.day
            ? TrendsScreenState.efficiencyDay
            : TrendsScreenState.efficiencyDisabled;
      case TrendsMetric.sleepHrs:
        return switch (period.value) {
          TrendPeriod.day => TrendsScreenState.sleepHrsDay,
          TrendPeriod.week => TrendsScreenState.sleepHrsWeek,
          TrendPeriod.month => TrendsScreenState.sleepHrsMonth,
          TrendPeriod.sixMonths => TrendsScreenState.sleepHrsSixMonths,
          TrendPeriod.year => TrendsScreenState.sleepHrsSixMonths,
        };
      case TrendsMetric.inBed:
        return switch (period.value) {
          TrendPeriod.day => TrendsScreenState.inBedDay,
          TrendPeriod.week => TrendsScreenState.inBedWeek,
          TrendPeriod.month => TrendsScreenState.inBedMonth,
          TrendPeriod.sixMonths => TrendsScreenState.inBedSixMonths,
          TrendPeriod.year => TrendsScreenState.inBedSixMonths,
        };
    }
  }

  // Shared page states.

  /// Whether a range period loads a trend request. Heart rate, Avg HR and
  /// Efficiency keep their day-only frames on every period.
  bool get _loadsTrend =>
      metric.value != TrendsMetric.heartRate &&
      metric.value != TrendsMetric.avgHr &&
      metric.value != TrendsMetric.efficiency;

  /// The selected metric's day summary, when the metric draws one.
  ///
  /// Load and Calories are left out because a null value there means no
  /// workout and counts as 0, not a missing reading.
  MetricDaySummary? get _sharedDaySummary => switch (metric.value) {
    TrendsMetric.hrv => hrvDay.value,
    TrendsMetric.rhr => rhrDay.value,
    TrendsMetric.heartRate => heartRateDay.value,
    TrendsMetric.spo2 => spo2Day.value,
    TrendsMetric.breath => breathDay.value,
    TrendsMetric.temp => tempDay.value?.minute,
    TrendsMetric.avgHr => avgHrDay.value?.metric,
    TrendsMetric.efficiency => efficiencyDay.value?.metric,
    TrendsMetric.sleepHrs => sleepHrsDay.value?.metric,
    TrendsMetric.inBed => inBedDay.value?.metric,
    TrendsMetric.recovery ||
    TrendsMetric.sleep ||
    TrendsMetric.stress ||
    TrendsMetric.load ||
    TrendsMetric.calories => null,
  };

  /// Whether the selected metric draws a minute series, so a day with a
  /// summary and no packets is the shared summary-only state.
  bool get _hasMinuteSeries => switch (metric.value) {
    TrendsMetric.hrv ||
    TrendsMetric.heartRate ||
    TrendsMetric.spo2 ||
    TrendsMetric.breath ||
    TrendsMetric.temp ||
    TrendsMetric.avgHr => true,
    _ => false,
  };

  /// The shared day state, in the order the frames decide it: no row, then a
  /// row without the metric, then the metric without its minutes, then the
  /// summary alone.
  TrendsScreenState? get _sharedDayState {
    final day = _sharedDaySummary;
    if (day == null) return null;
    if (!day.hasDay) return TrendsScreenState.noDayData;
    if (day.value == null) return TrendsScreenState.dayNoReading;
    if (day.seriesFailed) return TrendsScreenState.seriesError;
    if (_hasMinuteSeries && day.points == 0) {
      return TrendsScreenState.daySummaryOnly;
    }
    return null;
  }

  /// Whether the loaded range has at least one value. A summary can carry
  /// served daily values without a filled count, so both are checked.
  bool get _trendHasData => switch (metric.value) {
    TrendsMetric.recovery => recoveryTrend.value?.average != null,
    TrendsMetric.sleep => sleepTrend.value?.averageScore != null,
    TrendsMetric.stress => stressTrend.value?.average != null,
    TrendsMetric.hrv => _hasTrendValues(hrvTrend.value),
    TrendsMetric.rhr => _hasTrendValues(rhrTrend.value),
    TrendsMetric.spo2 => _hasTrendValues(spo2Trend.value),
    TrendsMetric.breath => _hasTrendValues(breathTrend.value),
    TrendsMetric.temp => _hasTrendValues(tempTrend.value),
    TrendsMetric.load => loadTrend.value?.average != null,
    TrendsMetric.calories => caloriesTrend.value?.average != null,
    TrendsMetric.sleepHrs => _hasTrendValues(sleepHrsTrend.value),
    TrendsMetric.inBed => _hasTrendValues(inBedTrend.value),
    TrendsMetric.heartRate ||
    TrendsMetric.avgHr ||
    TrendsMetric.efficiency => true,
  };

  bool _hasTrendValues(MetricTrendSummary? trend) =>
      trend != null &&
      (trend.daysWithData > 0 ||
          trend.dailyValues.any((value) => value != null));

  /// The day pill beside the shared frames, or null when the band or the day
  /// value is missing, or the metric has no pill rule.
  ///
  /// HRV reads higher as good: above the band is good, inside is normal and
  /// below is low. Resting heart rate is inverted: below the band is good,
  /// inside is normal and above is high.
  MetricPill? get metricPill => switch (metric.value) {
    TrendsMetric.hrv => _pill(
      value: hrvDay.value?.value,
      low: hrvBandLow,
      high: hrvBandHigh,
      higherIsBetter: true,
    ),
    TrendsMetric.rhr => _pill(
      value: rhrDay.value?.value,
      low: rhrBandLow,
      high: rhrBandHigh,
      higherIsBetter: false,
    ),
    _ => null,
  };

  MetricPill? _pill({
    required double? value,
    required double? low,
    required double? high,
    required bool higherIsBetter,
  }) {
    if (value == null || low == null || high == null) return null;
    if (higherIsBetter) {
      if (value > high) return MetricPill.good;
      if (value < low) return MetricPill.low;
      return MetricPill.normal;
    }
    if (value < low) return MetricPill.good;
    if (value > high) return MetricPill.high;
    return MetricPill.normal;
  }

  // Recovery day.

  String get recoveryValueText => _intText(recoveryDay.value?.readiness);

  String get recoveryBaselineText =>
      _number(recoveryDay.value?.baselineAverage, 0);

  String get hrvValueText => _number(recoveryDay.value?.hrv.value, 0);

  String get hrvDeltaText => _deltaText(recoveryDay.value?.hrv.delta);

  String get restingHrValueText =>
      _number(recoveryDay.value?.restingHr.value, 0);

  String get restingHrDeltaText =>
      _deltaText(recoveryDay.value?.restingHr.delta);

  String get breathValueText => _number(recoveryDay.value?.breath.value, 1);

  String get breathDeltaText => _deltaText(recoveryDay.value?.breath.delta);

  String get sleepValueText => _number(recoveryDay.value?.sleep.value, 0);

  String get sleepDeltaText => _deltaText(recoveryDay.value?.sleep.delta);

  // Recovery ranges.

  String get recoveryAverageText => _number(recoveryTrend.value?.average, 0);

  String get recoveryTodayValueText => _intText(recoveryTrend.value?.today);

  String get recoveryGoodText => _countText(recoveryTrend.value?.goodDays);

  String get recoveryFairText => _countText(recoveryTrend.value?.fairDays);

  String get recoveryLowText => _countText(recoveryTrend.value?.lowDays);

  // Year frame.

  /// The readiness year chart's value domain, read from the OpenPencil bars:
  /// week 29's 35 px bar is the 54 low and the 126 px bar is the 79 high.
  static const double _readinessYearMin = 44;
  static const double _readinessYearMax = 80;

  /// Whether the year frame draws the good, fair and low week counts. The
  /// server bands only readiness.
  bool get yearHasCounts => metric.value == TrendsMetric.recovery;

  /// The values the year bars span: the fixed readiness domain, or zero to the
  /// highest weekly average for a metric without one.
  ({double min, double max}) get yearDomain {
    if (yearHasCounts) {
      return (min: _readinessYearMin, max: _readinessYearMax);
    }
    final top = yearTrend?.maxAverage ?? 0;
    return (min: 0, max: top > 0 ? top : 1);
  }

  /// Fewer weeks with data than this and the year frame draws its sparse
  /// state: every week without a value keeps an 8 px bar.
  static const int sparseYearWeeks = 40;

  YearTrend? get yearTrend => yearSummary.value?.trend;

  /// The days a year page's end moves forward in one step: 52 whole weeks.
  static const int _yearPageDays = 52 * 7;

  /// Only a range ending today can carry a TODAY chip.
  bool get yearIsLatest => yearTo.value == null && isToday;

  /// Whether the year chart can page back: a year is on screen to page from.
  bool get yearCanPrevious =>
      isYearFrame &&
      yearStatus.value == LoadStatus.ready &&
      !connectivityOffline &&
      yearTrend != null;

  /// Whether the year chart can page forward: it is on a past year.
  bool get yearCanNext => yearCanPrevious && yearTo.value != null;

  /// Pages to the year that ends the day before the shown year starts, so the
  /// two never share a week.
  Future<void> showPreviousYear() async {
    final trend = yearTrend;
    if (!yearCanPrevious || trend == null) return;
    yearTo.value = shiftDayKey(trend.fromDayKey, -1);
    await load();
  }

  /// Page forward to the selected day, including its partial final week.
  Future<void> showNextYear() async {
    final trend = yearTrend;
    if (!yearCanNext || trend == null) return;
    final next = shiftDayKey(trend.toDayKey, _yearPageDays);
    yearTo.value = next.compareTo(dayKey.value) < 0 ? next : null;
    await load();
  }

  bool get yearSparse => (yearTrend?.weeksWithData ?? 0) < sparseYearWeeks;

  bool get connectivityOffline => _connectivity?.offline.value ?? false;

  /// The saved copy's time, when the app shows a cached year.
  String? get savedCopyTime {
    final at = _connectivity?.savedCopyAt.value;
    return at == null ? null : formatChartTime(at);
  }

  String get yearAverageText => _number(yearTrend?.average, 0);

  String get yearTodayValueText => _intText(yearSummary.value?.today);

  String get yearGoodText => _countText(yearTrend?.counts.good);

  String get yearFairText => _countText(yearTrend?.counts.fair);

  String get yearLowText => _countText(yearTrend?.counts.low);

  String get yearMinText => _number(yearTrend?.minAverage, 0);

  String get yearMaxText => _number(yearTrend?.maxAverage, 0);

  // Sleep day.

  String get sleepScoreText => _intText(sleepDay.value?.score);

  String get sleepTotalText => _durationText(sleepDay.value?.totalMins);

  String get sleepStartText => _timeText(sleepDay.value?.startedAt);

  String get sleepEndText => _timeText(sleepDay.value?.endedAt);

  String get sleepLightText => _durationText(sleepDay.value?.lightMins);

  String get sleepRemText => _durationText(sleepDay.value?.remMins);

  String get sleepDeepText => _durationText(sleepDay.value?.deepMins);

  String get sleepAwakeText => _durationText(sleepDay.value?.awakeMins);

  String get sleepInBedText => _durationText(sleepDay.value?.inBedMins);

  String get sleepEfficiencyText => _intText(sleepDay.value?.efficiencyPct);

  String get sleepWokeText => _intText(sleepDay.value?.wakeEvents);

  String get sleepNapsText => _intText(sleepDay.value?.naps);

  String get sleepVsPriorText {
    final delta = sleepDay.value?.vsPrior30AsleepMins;
    return delta == null ? '—' : _signedInt(delta);
  }

  // Sleep ranges.

  String get sleepAverageText => _number(sleepTrend.value?.averageScore, 0);

  String get sleepTodayValueText => _intText(sleepTrend.value?.today);

  String get sleepAverageAsleepText =>
      _durationText(sleepTrend.value?.averageAsleepMins);

  String get sleepAverageEfficiencyText =>
      _intText(sleepTrend.value?.averageEfficiencyPct);

  String get sleepShortNightsText => _countText(sleepTrend.value?.shortNights);

  // Stress day.

  String get stressValueText => _number(stressDay.value?.average, 0);

  String get stressWholeDayLowText =>
      _minutesText(stressDay.value?.wholeDay, StressZone.low);

  String get stressWholeDayMediumText =>
      _minutesText(stressDay.value?.wholeDay, StressZone.medium);

  String get stressWholeDayHighText =>
      _minutesText(stressDay.value?.wholeDay, StressZone.high);

  // Stress ranges.

  String get stressAverageText => _number(stressTrend.value?.average, 1);

  String get stressTodayValueText => _number(stressTrend.value?.today, 0);

  String get stressLowText => _countText(stressTrend.value?.lowDays);

  String get stressMediumText => _countText(stressTrend.value?.mediumDays);

  String get stressHighText => _countText(stressTrend.value?.highDays);

  // HRV day and range.

  String get hrvTodayText => _intValue(hrvDay.value?.value);
  String get hrvDayAverageText => _intValue(hrvDay.value?.average);
  String get hrvDayMinText => _intValue(hrvDay.value?.min);
  String get hrvDayMaxText => _intValue(hrvDay.value?.max);
  String get hrvDayPointsText => _countText(hrvDay.value?.points);

  String get hrvRangeAverageText => _fixed(hrvTrend.value?.average, 1);
  String get hrvRangeTodayText => _intValue(hrvTrend.value?.today);
  String get hrvRangeMinText => _intValue(hrvTrend.value?.min);
  String get hrvRangeMaxText => _intValue(hrvTrend.value?.max);
  String get hrvRangeDaysText => _countText(hrvTrend.value?.daysWithData);

  // RHR day and range.

  String get rhrValueText => _intValue(rhrDay.value?.value);
  String get rhrBaselineText => _fixed(rhrDay.value?.baseline, 1);
  String get rhrDeltaText => _deltaText(rhrDay.value?.delta);

  String get rhrRangeAverageText => _fixed(rhrTrend.value?.average, 1);
  String get rhrRangeTodayText => _intValue(rhrTrend.value?.today);
  String get rhrRangeMinText => _intValue(rhrTrend.value?.min);
  String get rhrRangeMaxText => _intValue(rhrTrend.value?.max);
  String get rhrRangeDaysText => _countText(rhrTrend.value?.daysWithData);

  // Heart rate day.

  String get hrValueText => _intValue(heartRateDay.value?.value);
  String get hrLatestTimeText => _timeText(heartRateDay.value?.latestAt);
  String get hrAverageText => _intValue(heartRateDay.value?.average);
  String get hrMinText => _intValue(heartRateDay.value?.min);
  String get hrMaxText => _intValue(heartRateDay.value?.max);
  String get hrPointsText {
    final day = heartRateDay.value;
    return day == null ? '—' : formatStepCount(day.points);
  }

  // SpO2 day and range.

  String get spo2ValueText => _intValue(spo2Day.value?.value);
  String get spo2AverageText => _fixed(spo2Day.value?.average, 1);
  String get spo2MinText => _intValue(spo2Day.value?.min);
  String get spo2MaxText => _intValue(spo2Day.value?.max);
  String get spo2PointsText => _countText(spo2Day.value?.points);

  String get spo2RangeAverageText => _fixed(spo2Trend.value?.average, 1);
  String get spo2RangeTodayText => _intValue(spo2Trend.value?.today);
  String get spo2RangeMinText => _intValue(spo2Trend.value?.min);
  String get spo2RangeMaxText => _intValue(spo2Trend.value?.max);
  String get spo2RangeDaysText => _countText(spo2Trend.value?.daysWithData);

  // Breath day.

  String get breathDayValueText => _fixed(breathDay.value?.value, 1);

  // HRV · SDNN.

  String get sdnnTodayText => _intValue(sdnn.value?.summary?.todayMs);
  String get sdnnAvg30Text => _fixed(sdnn.value?.summary?.avg30Ms, 1);
  String get sdnnAvg7Text => _fixed(sdnn.value?.summary?.avg7Ms, 1);
  String get sdnnDays30Text => _countText(sdnn.value?.summary?.days30);
  String get sdnnDays7Text => _countText(sdnn.value?.summary?.days7);
  String get sdnnUsualLow30Text => _intValue(sdnn.value?.summary?.usualLow30Ms);
  String get sdnnUsualHigh30Text =>
      _intValue(sdnn.value?.summary?.usualHigh30Ms);
  String get sdnnUsualLow7Text => _intValue(sdnn.value?.summary?.usualLow7Ms);
  String get sdnnUsualHigh7Text => _intValue(sdnn.value?.summary?.usualHigh7Ms);

  String get rmssdTodayText => _intValue(sdnn.value?.rmssd.today);
  String get rmssdAverageText => _fixed(sdnn.value?.rmssd.average, 1);
  String get rmssdMinText => _intValue(sdnn.value?.rmssd.min);
  String get rmssdMaxText => _intValue(sdnn.value?.rmssd.max);
  String get rmssdDaysText => _countText(sdnn.value?.rmssd.daysWithData);

  // Temp day and range.

  String get tempValueText => _signedDecimal(tempDay.value?.minute.value, 1);

  String get tempAverageText =>
      _signedDecimal(tempDay.value?.minute.average, 1);

  String get tempMinText => _signedDecimal(tempDay.value?.minute.min, 1);

  String get tempMaxText => _signedDecimal(tempDay.value?.minute.max, 1);

  String get tempPointsText => _countText(tempDay.value?.minute.points);

  String get tempLastNightText =>
      _signedDecimal(tempDay.value?.minute.value, 1);

  String get tempBaselineText =>
      _signedDecimal(tempDay.value?.minute.baseline, 1);

  String get tempInRangeText => _countText(tempDay.value?.nightsInRange);

  String get tempRangeAverageText =>
      _signedDecimal(tempTrend.value?.average, 1);

  String get tempRangeTodayText => _signedDecimal(tempTrend.value?.today, 1);

  String get tempRangeGoodText => _bandCountText(tempTrend.value, 0);

  String get tempRangeFairText => _bandCountText(tempTrend.value, 1);

  String get tempRangeLowText => _bandCountText(tempTrend.value, 2);

  // Load day and range.

  String get loadValueText => _fixed(loadDay.value?.metric.value, 1);

  String get loadDeltaText => _signedDecimal(loadDay.value?.metric.delta, 1);

  String get loadTodayText => _fixed(loadDay.value?.metric.value, 1);

  String get loadStepsText {
    final steps = loadDay.value?.steps;
    return steps == null ? '—' : formatStepCount(steps);
  }

  String get loadZones1to3Text =>
      _zoneDurationText(loadDay.value?.zones1to3Sec);

  String get loadZones4to5Text =>
      _zoneDurationText(loadDay.value?.zones4to5Sec);

  String get loadRangeAverageText => _fixed(loadTrend.value?.average, 1);

  String get loadRangeTodayText => _fixed(loadTrend.value?.today, 1);

  String get loadRangeHardText => _bandCountText(loadTrend.value, 0);

  String get loadRangeSteadyText => _bandCountText(loadTrend.value, 1);

  String get loadRangeEasyText => _bandCountText(loadTrend.value, 2);

  // Calories day and range.

  String get caloriesValueText => _kcalText(caloriesDay.value?.metric.value);

  String get caloriesDeltaText =>
      _signedDecimal(caloriesDay.value?.metric.delta, 0);

  String get caloriesSessionsText =>
      _countText(caloriesDay.value?.workoutCount);

  String get caloriesDayTotalText =>
      _kcalText(caloriesDay.value?.dayTotalKcal?.toDouble());

  List<({String name, String value})> get caloriesWorkoutRows => [
    for (final workout
        in caloriesDay.value?.workouts ?? const <WorkoutCalories>[])
      (name: workout.sportName, value: formatStepCount(workout.kcal)),
  ];

  String get caloriesRangeAverageText =>
      _kcalText(caloriesTrend.value?.average);

  String get caloriesRangeTodayText => _kcalText(caloriesTrend.value?.today);

  String get caloriesRangeBigText => _bandCountText(caloriesTrend.value, 0);

  String get caloriesRangeMidText => _bandCountText(caloriesTrend.value, 1);

  String get caloriesRangeLowText => _bandCountText(caloriesTrend.value, 2);

  // Avg HR day.

  String get avgHrValueText => _intValue(avgHrDay.value?.metric.value);

  String get avgHrAverageText => _intValue(avgHrDay.value?.metric.average);

  String get avgHrMinText => _intValue(avgHrDay.value?.metric.min);

  String get avgHrMaxText => _intValue(avgHrDay.value?.metric.max);

  String get avgHrPointsText => _pointsText(avgHrDay.value?.metric);

  /// The chart's normal band: the 30-day mean avgHr plus or minus 5 bpm, the
  /// same rule as the day chip. Null when the mean is missing, so no band is
  /// drawn.
  double? get avgHrBandLow {
    final mean = avgHrDay.value?.mean;
    return mean == null ? null : mean - 5;
  }

  double? get avgHrBandHigh {
    final mean = avgHrDay.value?.mean;
    return mean == null ? null : mean + 5;
  }

  // Efficiency day.

  String get efficiencyValueText =>
      _intValue(efficiencyDay.value?.metric.value);

  String get efficiencyAsleepText =>
      _durationText(efficiencyDay.value?.night.asleepMins);

  String get efficiencyAwakeText =>
      _durationText(efficiencyDay.value?.night.awakeMins);

  String get efficiencyInBedText =>
      _durationText(efficiencyDay.value?.night.inBedMins);

  String get efficiencyDeepRemText =>
      _durationText(efficiencyDay.value?.night.deepPlusRemMins);

  // Sleep hrs day and range.

  String get sleepHrsValueText => _hoursText(sleepHrsDay.value?.metric.value);

  String get sleepHrsDeltaText =>
      _hoursDeltaText(sleepHrsDay.value?.metric.delta);

  String get sleepHrsScoreText => _intText(sleepHrsDay.value?.night.score);

  String get sleepHrsLightsOutText =>
      _timeText(sleepHrsDay.value?.night.lightsOutAt);

  String get sleepHrsWokeText => _timeText(sleepHrsDay.value?.night.wokeAt);

  String get sleepHrsEfficiencyText =>
      _intText(sleepHrsDay.value?.night.efficiencyPct);

  String get sleepHrsInBedText =>
      _durationText(sleepHrsDay.value?.night.inBedMins);

  String get sleepHrsRangeAverageText =>
      _hoursText(sleepHrsTrend.value?.average);

  String get sleepHrsRangeTodayText => _hoursText(sleepHrsTrend.value?.today);

  String get sleepHrsRangeGoodText => _bandCountText(sleepHrsTrend.value, 0);

  String get sleepHrsRangeFairText => _bandCountText(sleepHrsTrend.value, 1);

  String get sleepHrsRangeLowText => _bandCountText(sleepHrsTrend.value, 2);

  // In bed day and range.

  String get inBedValueText => _hoursText(inBedDay.value?.metric.value);

  String get inBedDeltaText => _hoursDeltaText(inBedDay.value?.metric.delta);

  String get inBedAsleepText => _durationText(inBedDay.value?.night.asleepMins);

  String get inBedAwakeText => _durationText(inBedDay.value?.night.awakeMins);

  String get inBedEfficiencyText =>
      _intText(inBedDay.value?.night.efficiencyPct);

  String get inBedRangeAverageText => _hoursText(inBedTrend.value?.average);

  String get inBedRangeTodayText => _hoursText(inBedTrend.value?.today);

  String get inBedRangeGoodText => _bandCountText(inBedTrend.value, 0);

  String get inBedRangeFairText => _bandCountText(inBedTrend.value, 1);

  String get inBedRangeLowText => _bandCountText(inBedTrend.value, 2);

  // Banded counts and dots.

  /// The selected banded metric, or null for every other row.
  BandedMetric? get _bandedMetric => switch (metric.value) {
    TrendsMetric.temp => BandedMetric.temp,
    TrendsMetric.load => BandedMetric.load,
    TrendsMetric.calories => BandedMetric.calories,
    TrendsMetric.sleepHrs => BandedMetric.sleepHrs,
    TrendsMetric.inBed => BandedMetric.inBed,
    _ => null,
  };

  /// The loaded range summary of the selected banded metric.
  MetricTrendSummary? get _bandedTrend => switch (metric.value) {
    TrendsMetric.temp => tempTrend.value,
    TrendsMetric.load => loadTrend.value,
    TrendsMetric.calories => caloriesTrend.value,
    TrendsMetric.sleepHrs => sleepHrsTrend.value,
    TrendsMetric.inBed => inBedTrend.value,
    _ => null,
  };

  /// The period's three band counts, from its daily values.
  ///
  /// W counts 7 days, M 30 and 6M 180. A metric without bands returns zeros.
  BandCounts get bandCounts {
    final banded = _bandedMetric;
    if (banded == null) return const BandCounts();
    return countBands(banded, _bandedTrend?.dailyValues ?? const <double?>[]);
  }

  /// The period's dots: one band per day for W and M, 12 fifteen-day dots for
  /// 6M. The last daily dot is today.
  List<TrendBand?> get dots {
    final banded = _bandedMetric;
    if (banded == null) return const [];
    final values = _bandedTrend?.dailyValues ?? const <double?>[];
    if (period.value == TrendPeriod.sixMonths) {
      return sixMonthDots(banded, values);
    }
    return [for (final value in values) trendBand(banded, value)];
  }

  String _intValue(double? value) => value?.round().toString() ?? '—';

  String _fixed(double? value, int decimals) {
    if (value == null) return '—';
    return value.toStringAsFixed(decimals);
  }

  String _timeText(DateTime? value) =>
      value == null ? '—' : formatChartTime(value);

  String _minutesText(StressZoneBreakdown? split, StressZone zone) {
    if (split == null || !split.hasData) return '—';
    return _durationText(split.minutesIn(zone));
  }

  String _durationText(int? mins) {
    if (mins == null) return '—';
    if (mins < 60) return '${mins}m';
    return '${mins ~/ 60}h ${mins % 60}m';
  }

  String _signedDecimal(double? value, int decimals) {
    if (value == null) return '—';
    final rounded = double.parse(value.toStringAsFixed(decimals));
    final text = rounded.abs().toStringAsFixed(decimals);
    return '${rounded < 0 ? '-' : '+'}$text';
  }

  String _kcalText(double? value) {
    if (value == null) return '—';
    return formatStepCount(value.round());
  }

  String _hoursText(double? minutes) {
    if (minutes == null) return '—';
    return (minutes / 60).toStringAsFixed(1);
  }

  String _hoursDeltaText(double? minutesDelta) {
    if (minutesDelta == null) return '—';
    return _signedDecimal(minutesDelta / 60, 1);
  }

  String _zoneDurationText(int? seconds) {
    if (seconds == null) return '—';
    final minutes = seconds ~/ 60;
    final minuteText = (minutes % 60).toString().padLeft(2, '0');
    return '${minutes ~/ 60}h ${minuteText}m';
  }

  String _pointsText(MetricDaySummary? day) {
    if (day == null) return '—';
    return formatStepCount(day.points);
  }

  String _bandCountText(MetricTrendSummary? trend, int index) {
    if (trend == null) return '—';
    final counts = bandCounts;
    final value = switch (index) {
      0 => counts.good,
      1 => counts.fair,
      _ => counts.low,
    };
    return value.toString();
  }

  String _intText(int? value) => value?.toString() ?? '—';

  String _countText(int? value) => value?.toString() ?? '—';

  String _number(double? value, int decimals) {
    if (value == null) return '—';
    if (decimals == 0) return value.round().toString();
    final text = value.toStringAsFixed(decimals);
    return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
  }

  String _deltaText(double? delta) {
    if (delta == null) return '';
    final rounded = double.parse(delta.toStringAsFixed(1));
    if (rounded == 0) return '0';
    final sign = rounded > 0 ? '+' : '−';
    return '$sign${_number(rounded.abs(), 1)}';
  }

  String _signedInt(int value) {
    if (value == 0) return '0';
    return '${value > 0 ? '+' : '−'}${value.abs()}';
  }
}
