import 'dart:async';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/app/data/models/your_normal.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';

/// The Your normal page states OpenPencil draws (`health-metrics/your-normal`).
enum YourNormalPageState {
  loading,
  failed,
  offline,
  buildingBaseline,
  rangeExpanded,
  ranges,
}

/// Health metrics › Your normal: each overnight signal against the user's own
/// usual band, and the 30-night chart of one opened signal.
class YourNormalController extends GetxController {
  YourNormalController({
    required String dayKey,
    required YourNormalService normal,
    required TrendsService trends,
    required ConnectivityState connectivity,
  }) : dayKey = dayKey.obs,
       _normal = normal,
       _trends = trends,
       _connectivity = connectivity;

  static final DateFormat _clock = DateFormat('HH:mm');

  final YourNormalService _normal;
  final TrendsService _trends;
  final ConnectivityState _connectivity;

  /// The day this page shows; [setDay] moves it.
  final RxString dayKey;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<YourNormal> data = Rxn<YourNormal>();

  /// The signal whose 30-night chart is open, one at a time.
  final RxnString expandedId = RxnString();

  /// The loaded chart for [expandedId]; null while it is still reading.
  final Rxn<MetricTrendSummary> trend = Rxn<MetricTrendSummary>();

  /// The chart card's own load state, separate from the page.
  final Rx<LoadStatus> trendStatus = LoadStatus.loading.obs;

  /// Counts loads so a slow earlier reply cannot replace a newer one.
  int _generation = 0;

  /// Counts chart reads separately: bumped on every expand, collapse and
  /// retry, so an old chart reply, same signal included, never lands.
  int _chartGeneration = 0;

  /// The page state OpenPencil names, in a fixed priority order: the request first,
  /// then the saved copy, then a baseline still being built, then the opened
  /// range, then the personal ranges.
  YourNormalPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return YourNormalPageState.loading;
      case LoadStatus.failed:
      case LoadStatus.notConfigured:
        return YourNormalPageState.failed;
      case LoadStatus.ready:
        break;
    }
    if (data.value == null) return YourNormalPageState.failed;
    if (_connectivity.offline.value) return YourNormalPageState.offline;
    if (isBuilding) return YourNormalPageState.buildingBaseline;
    if (expandedId.value != null) return YourNormalPageState.rangeExpanded;
    return YourNormalPageState.ranges;
  }

  YourNormalBaseline? get baseline => data.value?.baseline;

  int get baselineNights => baseline?.nights ?? 0;

  int get baselineOf => baseline?.of ?? 0;

  /// True until the usual bands have all their nights.
  bool get isBuilding => baseline != null && !baseline!.isSettled;

  List<YourNormalSignal> get signals =>
      data.value?.signals ?? const <YourNormalSignal>[];

  /// True when the signal has a value inside its own usual band, both edges
  /// included.
  bool signalInRange(YourNormalSignal signal) =>
      normalZone(signal.today, signal) == NormalZone.normal;

  int get inRangeCount => signals.where(signalInRange).length;

  int get signalCount => signals.length;

  bool get allNormal => signalCount > 0 && inRangeCount == signalCount;

  /// The nights every signal counted, for the shared 30-night grid.
  int get countedNights {
    int? lowest;
    for (final signal in signals) {
      final nights = signal.nightsCounted;
      if (nights == null) continue;
      if (lowest == null || nights < lowest) lowest = nights;
    }
    return lowest ?? 0;
  }

  /// The partial nights any signal has, for the shared 30-night grid.
  int get partialNights {
    var highest = 0;
    for (final signal in signals) {
      final nights = signal.partialNights;
      if (nights != null && nights > highest) highest = nights;
    }
    return highest;
  }

  YourNormalSignal? get expandedSignal {
    final id = expandedId.value;
    return id == null ? null : data.value?.signal(id);
  }

  double? get expandedLow => expandedSignal?.low;

  double? get expandedHigh => expandedSignal?.high;

  /// The middle of the usual band, or null without both edges.
  double? get expandedMiddle {
    final low = expandedLow;
    final high = expandedHigh;
    return low == null || high == null ? null : (low + high) / 2;
  }

  double? get expandedPreviousLow => expandedSignal?.previousLow;

  double? get expandedPreviousHigh => expandedSignal?.previousHigh;

  /// The opened signal's served values, oldest first; a day without a value
  /// stays null.
  List<double?> get chartValues =>
      trend.value?.dailyValues ?? const <double?>[];

  String? get chartFromDayKey => trend.value?.fromDayKey;

  String? get chartToDayKey => trend.value?.toDayKey;

  bool get chartHasValues => chartValues.any((value) => value != null);

  /// `09:40`, the saved copy's IST time while offline.
  String? get savedCopyClock {
    final saved = _connectivity.savedCopyAt.value;
    return saved == null ? null : _clock.format(istWallClock(saved));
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
    collapse();
    await load();
  }

  void retry() => unawaited(load());

  /// Opens one signal's 30-night chart over the month ending on [dayKey].
  Future<void> expand(String id) async {
    if (data.value?.signal(id) == null) return;
    expandedId.value = id;
    await _readTrend(id);
  }

  void collapse() {
    _chartGeneration++;
    expandedId.value = null;
    trend.value = null;
    trendStatus.value = LoadStatus.loading;
  }

  Future<void> toggle(String id) async {
    if (expandedId.value == id) {
      collapse();
      return;
    }
    await expand(id);
  }

  /// Reads the opened chart again after a failed read.
  Future<void> retryTrend() async {
    final id = expandedId.value;
    if (id != null) await _readTrend(id);
  }

  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    final key = dayKey.value;
    try {
      final day = await _normal.fetchDay(key);
      if (generation != _generation) return;
      data.value = day;
      status.value = LoadStatus.ready;
    } on ApiException catch (error) {
      if (generation != _generation) return;
      status.value = error.type == ApiFailureType.notConfigured
          ? LoadStatus.notConfigured
          : LoadStatus.failed;
    } catch (_) {
      if (generation != _generation) return;
      status.value = LoadStatus.failed;
    }
  }

  Future<void> _readTrend(String id) async {
    final generation = ++_chartGeneration;
    final key = dayKey.value;
    trendStatus.value = LoadStatus.loading;
    trend.value = null;
    try {
      final summary = await _trendFor(id, key);
      if (generation != _chartGeneration) return;
      trend.value = summary;
      trendStatus.value = LoadStatus.ready;
    } on ApiException catch (error) {
      if (generation != _chartGeneration) return;
      trendStatus.value = error.type == ApiFailureType.notConfigured
          ? LoadStatus.notConfigured
          : LoadStatus.failed;
    } catch (_) {
      if (generation != _chartGeneration) return;
      trendStatus.value = LoadStatus.failed;
    }
  }

  Future<MetricTrendSummary> _trendFor(String id, String key) => switch (id) {
    'hrv' => _trends.hrvTrend(dayKey: key, period: TrendPeriod.month),
    'rhr' => _trends.rhrTrend(dayKey: key, period: TrendPeriod.month),
    'breath' => _trends.breathTrend(dayKey: key, period: TrendPeriod.month),
    'temp' => _trends.tempTrend(dayKey: key, period: TrendPeriod.month),
    _ => throw ApiException.malformed(
      path: '/api/your-normal',
      cause: FormatException('Unknown signal: $id'),
    ),
  };
}
