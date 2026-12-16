import 'dart:async';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/compare_series.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/energy_service.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';

/// The Compare page states OpenPencil draws (`health-metrics/compare`).
enum ComparePageState {
  loading,
  failed,
  offline,
  noOverlap,
  overlaid,
}

/// Health metrics › Compare: two metrics over the current period ending
/// today, the days they moved together and the sheet that picks the second
/// metric.
///
/// The server sends each day's relationship and the link label, so this
/// controller never decides either. The route still accepts a day so old
/// links open, but the series route has no end date: the page always reads
/// and labels the current period.
class CompareController extends GetxController {
  factory CompareController({
    required String metricA,
    String metricB = defaultMetricB,
    required MetricSeriesService metricSeries,
    required DailyMetricsService daily,
    required EnergyService energy,
    required HealthMetricsService healthMetrics,
    required NotesService notes,
    required ConnectivityState connectivity,
    DateTime Function()? now,
  }) {
    final pair = _pair(metricA, metricB);
    return CompareController._(
      metricA: pair.first,
      metricB: pair.second,
      dayKey: todayDayKey(now: now?.call()),
      metricSeries: metricSeries,
      daily: daily,
      energy: energy,
      healthMetrics: healthMetrics,
      notes: notes,
      connectivity: connectivity,
    );
  }

  CompareController._({
    required String metricA,
    required String metricB,
    required String dayKey,
    required MetricSeriesService metricSeries,
    required DailyMetricsService daily,
    required EnergyService energy,
    required HealthMetricsService healthMetrics,
    required NotesService notes,
    required ConnectivityState connectivity,
  }) : metricA = metricA.obs,
       metricB = metricB.obs,
       dayKey = dayKey.obs,
       _metricSeries = metricSeries,
       _daily = daily,
       _energy = energy,
       _health = healthMetrics,
       _notes = notes,
       _connectivity = connectivity;

  /// The first metric OpenPencil compares: HRV.
  static const String defaultMetricA = 'hrv';

  /// The second metric OpenPencil compares it with: Sleep score.
  static const String defaultMetricB = 'sleepScore';

  /// The data note slot on a chart with days in common.
  static const String overlaidSlot = 'health-metrics.compare.overlaid';

  /// The data note slot when the two metrics share no day.
  static const String noOverlapSlot = 'health-metrics.compare.no-overlap';

  /// The metric ids the picker offers, in the order OpenPencil lists them. Labels
  /// and units are view copy, so only ids travel.
  static const List<String> pickerIds = [
    'sleepScore',
    'restingHr',
    'stressAvg',
    'steps',
    'energy',
    'regularity',
  ];

  /// The ids the compare route accepts, in picker order: the picker's
  /// options, then the two the metric links pass as the first metric.
  static const List<String> supportedIds = [
    ...pickerIds,
    defaultMetricA,
    'vo2max',
  ];

  /// The pair the page opens with. An id this build does not support falls
  /// back to its default, and the second metric never equals the first.
  static ({String first, String second}) _pair(String first, String second) {
    final a = supportedIds.contains(first) ? first : defaultMetricA;
    final wanted = supportedIds.contains(second) ? second : defaultMetricB;
    return (first: a, second: wanted == a ? _nextSupported(a) : wanted);
  }

  static String _nextSupported(String id) {
    final index = supportedIds.indexOf(id);
    return supportedIds[(index + 1) % supportedIds.length];
  }

  static final DateFormat _clock = DateFormat('HH:mm');

  final MetricSeriesService _metricSeries;
  final DailyMetricsService _daily;
  final EnergyService _energy;
  final HealthMetricsService _health;
  final NotesService _notes;
  final ConnectivityState _connectivity;

  /// The metric the page compares from; set by the route.
  final RxString metricA;

  /// The metric the page compares with; [pickSecond] sets it.
  final RxString metricB;

  /// The period the chart draws; [setRange] sets it.
  final Rx<CompareRange> range = CompareRange.month.obs;

  /// The last day of the period: IST today. Always the current day, whatever
  /// day the route carried.
  final RxString dayKey;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<CompareSeries> compare = Rxn<CompareSeries>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// True while the picker sheet is open; the view stacks it over the page.
  final RxBool pickerOpen = false.obs;

  /// The picker's values by metric id. A metric without a reading has no
  /// entry, and its row draws the dash.
  final RxMap<String, num> picker = <String, num>{}.obs;

  /// The range the picker values belong to; null before the first read and
  /// after a range change, so an old reading can never show as the new one.
  String? _pickerQuery;

  int _generation = 0;

  /// The page state OpenPencil names, in a fixed priority order: the request first,
  /// then the saved copy, then a range with no shared day, then the chart.
  /// The picker sheet is an overlay and never changes this state.
  ComparePageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return ComparePageState.loading;
      case LoadStatus.failed:
      case LoadStatus.notConfigured:
        return ComparePageState.failed;
      case LoadStatus.ready:
        break;
    }
    if (compare.value == null) return ComparePageState.failed;
    if (_connectivity.offline.value) return ComparePageState.offline;
    if (!hasOverlap) return ComparePageState.noOverlap;
    return ComparePageState.overlaid;
  }

  /// The days both metrics moved together over the whole range, as the server
  /// counted them; null when it sends no count.
  int? get movedTogetherDays => compare.value?.movedTogetherDays;

  int get sharedDays => compare.value?.sharedDays ?? 0;

  double? get movedTogetherShare => compare.value?.movedTogetherShare;

  bool get hasOverlap => compare.value?.hasOverlap ?? false;

  /// The label the server set beside the count; the view picks the copy.
  CompareLink? get link => compare.value?.link;

  /// The days the server sent, oldest first.
  List<CompareDay> get days => compare.value?.series ?? const <CompareDay>[];

  /// The period's days, oldest first, ending on [dayKey]; empty when a day
  /// key cannot be read.
  List<String> get axisDays {
    final result = <String>[];
    for (var offset = range.value.days - 1; offset >= 0; offset--) {
      try {
        result.add(shiftDayKey(dayKey.value, -offset));
      } on FormatException {
        return const [];
      }
    }
    return result;
  }

  /// One entry per axis day, oldest first: the served state, or null when the
  /// server sent no day or no state.
  List<CompareDayState?> get dotStates {
    final byDay = <String, CompareDayState?>{
      for (final day in days) day.dayKey: day.state,
    };
    return [for (final key in axisDays) byDay[key]];
  }

  /// The picker rows the sheet can draw: every metric but the first, in OpenPencil's
  /// order.
  List<String> get pickerRows => [
    for (final id in pickerIds)
      if (id != metricA.value) id,
  ];

  /// The picker's value for [id], or null when that metric has no reading or
  /// the values belong to another range.
  num? pickerValue(String id) =>
      _pickerQuery == range.value.wire ? picker[id] : null;

  /// The data note slot for the current state; null on loading, failed and
  /// offline, whose notes are view copy.
  String? get noteSlot {
    switch (pageState) {
      case ComparePageState.overlaid:
        return overlaidSlot;
      case ComparePageState.noOverlap:
        return noOverlapSlot;
      case ComparePageState.loading:
      case ComparePageState.failed:
      case ComparePageState.offline:
        return null;
    }
  }

  /// The server's note for the current state, or null when it has none.
  String? get note {
    final slot = noteSlot;
    return slot == null ? null : dayNotes.value?.text(slot);
  }

  /// True when the phone reports no network; the failed notice reads it to
  /// pick its line.
  bool get phoneOffline => _connectivity.offline.value;

  /// `09:40`, the saved copy's IST time while offline.
  String? get savedCopyClock {
    final saved = _connectivity.savedCopyAt.value;
    return saved == null ? null : _clock.format(istWallClock(saved));
  }

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  void openPicker() => pickerOpen.value = true;

  void closePicker() => pickerOpen.value = false;

  /// Picks the second metric and reads the pair again. Picking the metric
  /// already chosen only closes the sheet.
  Future<void> pickSecond(String id) async {
    pickerOpen.value = false;
    if (!supportedIds.contains(id) ||
        id == metricA.value ||
        id == metricB.value) {
      return;
    }
    metricB.value = id;
    await load();
  }

  /// Swaps the two metrics, so the first pill's line becomes the second, and
  /// reads the pair again.
  Future<void> swap() async {
    final first = metricA.value;
    metricA.value = metricB.value;
    metricB.value = first;
    await load();
  }

  /// Draws [value] and reads it again. The picker's previews belong to the
  /// old range, so they clear until the new read answers.
  Future<void> setRange(CompareRange value) async {
    if (value == range.value) return;
    range.value = value;
    _pickerQuery = null;
    picker.clear();
    await load();
  }

  void retry() => unawaited(load());

  /// Reads the pair, the hand note and the picker's values. A picker read
  /// that fails leaves its rows without a preview; a pair that fails, or a
  /// reply for another pair or range, draws the notice.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    final key = dayKey.value;
    final first = metricA.value;
    final second = metricB.value;
    final period = range.value;
    final notes = _readNotes(key, generation);
    final pickerRead = _readPicker(key, generation, period);
    try {
      final series = await _metricSeries.fetchCompare(
        metricA: first,
        metricB: second,
        range: period,
      );
      if (generation != _generation) return;
      final samePair =
          series.metrics.length == 2 &&
          series.metrics[0] == first &&
          series.metrics[1] == second;
      if (!samePair || series.range != period.wire) {
        status.value = LoadStatus.failed;
      } else {
        compare.value = series;
        status.value = LoadStatus.ready;
      }
    } on ApiException catch (error) {
      if (generation != _generation) return;
      status.value = error.type == ApiFailureType.notConfigured
          ? LoadStatus.notConfigured
          : LoadStatus.failed;
    } catch (_) {
      if (generation != _generation) return;
      status.value = LoadStatus.failed;
    }
    await Future.wait([notes, pickerRead]);
  }

  Future<void> _readNotes(String key, int generation) async {
    try {
      final notes = await _notes.fetchDay(key);
      if (generation == _generation && key == dayKey.value) {
        dayNotes.value = notes;
      }
    } catch (error) {
      AppLogger.instance.log(
        'Compare notes failed',
        tag: 'health-metrics',
        error: error,
      );
    }
  }

  /// Reads what the picker sheet shows. Sleep, Resting HR, Stress and Steps
  /// come from one day read, so a failed read leaves those four previews
  /// empty; Energy and Regularity fail on their own. The values publish only
  /// for the range that asked for them.
  Future<void> _readPicker(
    String key,
    int generation,
    CompareRange query,
  ) async {
    final values = <String, num>{};

    Future<void> readDaily() async {
      try {
        final day = await _daily.fetchDay(key);
        if (day == null) return;
        void put(String id, num? value) {
          if (value != null) values[id] = value;
        }

        put('sleepScore', day.sleepScore);
        put('restingHr', day.restingHr);
        put('stressAvg', day.stressAvg);
        put('steps', day.steps);
      } catch (error) {
        AppLogger.instance.log(
          'Compare picker day failed',
          tag: 'health-metrics',
          error: error,
        );
      }
    }

    Future<void> readEnergy() async {
      try {
        final day = await _energy.fetchDay(key);
        final value = day.now;
        if (value != null) values['energy'] = value;
      } catch (error) {
        AppLogger.instance.log(
          'Compare picker energy failed',
          tag: 'health-metrics',
          error: error,
        );
      }
    }

    Future<void> readRegularity() async {
      try {
        final day = await _health.fetchRegularity(key);
        final value = day.index;
        if (value != null) values['regularity'] = value;
      } catch (error) {
        AppLogger.instance.log(
          'Compare picker regularity failed',
          tag: 'health-metrics',
          error: error,
        );
      }
    }

    await Future.wait([readDaily(), readEnergy(), readRegularity()]);
    if (generation != _generation || query != range.value) return;
    _pickerQuery = query.wire;
    picker.value = values;
  }
}
