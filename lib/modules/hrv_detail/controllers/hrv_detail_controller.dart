import 'dart:async';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/haptics/app_haptics.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/health_sample.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/data/models/your_normal.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/data/services/health/your_normal_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';

/// The HRV detail states OpenPencil draws.
///
/// [pageState] picks them in this order: [loading], [failed], [offline],
/// [noReading], [loaded]. A failed read wins over the offline banner because
/// the page has nothing to draw behind it; the offline banner wins over the
/// reading because it explains why the day is a saved copy.
enum HrvDetailPageState { loading, failed, offline, noReading, loaded }

/// The band chip a value earns against the user's usual HRV range.
enum HrvBand { low, normal, above }

/// One point of the night's HRV line.
class HrvChartPoint {
  const HrvChartPoint({required this.at, required this.value});

  /// The reading's instant, in UTC.
  final DateTime at;
  final double value;
}

/// One five minute bucket of the night's HRV line, the unit the scrub reads.
class HrvScrubBucket {
  const HrvScrubBucket({
    required this.start,
    required this.end,
    required this.average,
    required this.at,
  });

  /// The bucket's first instant, aligned to a five minute IST wall mark.
  final DateTime start;

  /// The bucket's last instant, five minutes after [start].
  final DateTime end;

  /// The mean of the readings in the bucket.
  final double average;

  /// The bucket's last reading, the instant the tooltip names.
  final DateTime at;
}

/// Day details › HRV: last night's reading against the user's usual range,
/// with a selectable week strip and a scrub over the night's line.
class HrvDetailController extends GetxController {
  HrvDetailController({
    required String dayKey,
    required DailyMetricsService metrics,
    required MetricSeriesService series,
    required SleepService sleep,
    required YourNormalService normal,
    required NotesService notes,
    required TrendsService trends,
    required AuthKeyStorage auth,
    required ConnectivityState connectivity,
    DateTime Function()? now,
    Duration Function()? elapsed,
  }) : _metrics = metrics,
       _series = series,
       _sleep = sleep,
       _normal = normal,
       _notes = notes,
       _trends = trends,
       _auth = auth,
       _connectivity = connectivity,
       _now = now ?? DateTime.now,
       _elapsed = elapsed ?? _stopwatch() {
    selectedDayKey = (validDayKey(dayKey) ?? todayDayKey(now: _now())).obs;
  }

  /// The hand note slot this row reads from the notes route.
  static const String noteSlot = 'today.related-rows';

  /// Days the strip draws, ending on local today.
  static const int stripDayCount = 7;

  /// Minutes each scrub bucket covers.
  static const int scrubBucketMinutes = 5;

  /// The least time between two scrub ticks of one gesture.
  static const Duration scrubTickGap = Duration(milliseconds: 50);

  static final DateFormat _titleFormat = DateFormat('EEE d MMM');

  final DailyMetricsService _metrics;
  final MetricSeriesService _series;
  final SleepService _sleep;
  final YourNormalService _normal;
  final NotesService _notes;
  final TrendsService _trends;
  final AuthKeyStorage _auth;
  final ConnectivityState _connectivity;
  final DateTime Function() _now;

  /// Time that only runs forward, for the scrub ticks.
  final Duration Function() _elapsed;

  static Duration Function() _stopwatch() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  /// When this gesture last ticked; null before its first tick.
  Duration? _lastScrubTick;

  /// The day the page draws. The strip moves it and reloads.
  late final RxString selectedDayKey;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<DayMetric> day = Rxn<DayMetric>();
  final Rxn<YourNormal> normal = Rxn<YourNormal>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();
  final Rxn<DateTime> lastSavedAt = Rxn<DateTime>();

  /// The band each fetched strip day draws, keyed by day key. A day without
  /// a reading is absent, so its dot stays hollow.
  final RxMap<String, ReadinessBand?> _stripBands =
      <String, ReadinessBand?>{}.obs;

  /// The scrub position, as a bucket index; null when the line is not being
  /// scrubbed.
  final RxnInt scrubIndex = RxnInt();

  /// True when the scrub sits at or past the last reading, so the chip reads
  /// the last value instead of a bucket average.
  final RxBool scrubAtEnd = false.obs;

  List<HrvChartPoint> _chart = const [];
  List<HrvScrubBucket> _buckets = const [];
  MetricTrendSummary? _trend;
  RecoveryDaySummary? _recovery;
  DateTime? _chartFrom;
  DateTime? _chartTo;
  int _generation = 0;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the selected day and everything the page draws beside it. The
  /// hand note and the strip fail on their own.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    day.value = null;
    normal.value = null;
    dayNotes.value = null;
    _trend = null;
    _recovery = null;
    _chart = const [];
    _buckets = const [];
    _chartFrom = null;
    _chartTo = null;
    scrubIndex.value = null;
    scrubAtEnd.value = false;

    final target = selectedDayKey.value;
    final notes = _readNotes(target, generation);
    final strip = _readStrip(generation);
    final saved = _readLastSavedAt();
    try {
      final results = await Future.wait<Object?>([
        _metrics.fetchDay(target),
        // Your normal is a later milestone's route: until the server serves
        // it, the page shows no normal bands instead of failing.
        unlessUnserved<YourNormal?>(() => _normal.fetchDay(target), null),
        _trends.hrvTrend(dayKey: target, period: TrendPeriod.week),
        _trends.recoveryDay(target),
        _series.fetchSeriesForDay(target),
        _sleep.fetchDay(target),
      ], eagerError: true);
      if (generation != _generation) return;
      day.value = results[0] as DayMetric?;
      normal.value = results[1] as YourNormal?;
      _trend = results[2] as MetricTrendSummary;
      _recovery = results[3] as RecoveryDaySummary;
      _setChart(results[4] as List<HealthSample>, results[5] as SleepDay?);
      status.value = LoadStatus.ready;
    } on ApiException {
      if (generation != _generation) return;
      status.value = LoadStatus.failed;
    } catch (error) {
      if (generation != _generation) return;
      AppLogger.instance.log(
        'HRV day read failed',
        tag: 'hrv_detail',
        error: error,
      );
      status.value = LoadStatus.failed;
    }
    await notes;
    await saved;
    await strip;
  }

  /// The state OpenPencil draws, in this order: loading, failed, offline, noReading,
  /// loaded.
  HrvDetailPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return HrvDetailPageState.loading;
      case LoadStatus.failed:
        return HrvDetailPageState.failed;
      case LoadStatus.ready:
        break;
    }
    if (isOffline) return HrvDetailPageState.offline;
    if (hrvMs == null) return HrvDetailPageState.noReading;
    return HrvDetailPageState.loaded;
  }

  /// The strip's days, oldest first, ending on local today.
  List<String> get stripDayKeys {
    final today = todayDayKey(now: _now());
    return [
      for (var offset = stripDayCount - 1; offset >= 0; offset--)
        shiftDayKey(today, -offset),
    ];
  }

  /// The dot one strip day draws, or null when the day has no reading.
  ReadinessBand? stripBand(String dayKey) => _stripBands[dayKey];

  /// True when the shown day is local today.
  bool get isToday => selectedDayKey.value == todayDayKey(now: _now());

  /// The shown day in OpenPencil's header form, for example `Fri 27 Nov`.
  String get title => _titleFormat.format(dayKeyToDate(selectedDayKey.value));

  /// True when the phone cannot reach the server and the day is a saved copy.
  bool get isOffline => _connectivity.offline.value;

  /// Hours since the saved copy was fetched; null when the phone has no stamp.
  int? get savedHoursAgo {
    final at = lastSavedAt.value;
    if (at == null) return null;
    final elapsed = _now().difference(at);
    if (elapsed.isNegative) return 0;
    return elapsed.inHours;
  }

  /// The night's reading. Null when the day has none.
  double? get hrvMs => day.value?.hrvRmssd;

  /// The user's usual HRV band for the shown day.
  double? get normalLow => _hrvSignal?.low;

  double? get normalHigh => _hrvSignal?.high;

  /// The seven night average ending on the shown day.
  double? get sevenNightAvg => _trend?.average;

  /// The served move against the usual band.
  double? get vsNormal => _recovery?.hrvDelta;

  /// The related rows, each null when the day has no value.
  int? get restingHr => day.value?.restingHr?.round();

  int? get recoveryScore => day.value?.readiness;

  int? get sleepScore => day.value?.sleepScore;

  /// The server's note for this row, or null when it has none.
  String? get note => dayNotes.value?.text(noteSlot);

  /// The night's line, oldest first. Empty when the day has no samples.
  List<HrvChartPoint> get chart => _chart;

  /// The axis start: the night's bedtime, or the first sample.
  DateTime? get chartFrom =>
      _chartFrom ?? (_chart.isEmpty ? null : _chart.first.at);

  /// The axis end: the night's wake time, or the last sample.
  DateTime? get chartTo => _chartTo ?? (_chart.isEmpty ? null : _chart.last.at);

  /// True while the line is being scrubbed.
  bool get scrubbing => scrubIndex.value != null;

  /// The five minute readings a scrub stops at, oldest first.
  List<HrvScrubBucket> get buckets => _buckets;

  /// The bucket under the scrub; null at the end or when not scrubbing.
  HrvScrubBucket? get scrubBucket {
    final index = scrubIndex.value;
    if (index == null || scrubAtEnd.value) return null;
    if (index < 0 || index >= _buckets.length) return null;
    return _buckets[index];
  }

  /// The instant the scrub tooltip names. Past the last reading it is that
  /// reading's instant.
  DateTime? get scrubAt {
    if (scrubIndex.value == null) return null;
    if (scrubAtEnd.value) return _chart.isEmpty ? null : _chart.last.at;
    return scrubBucket?.at;
  }

  /// The value the hero shows: the day's reading, or the scrub value while
  /// the line is being scrubbed.
  double? get readingValue => scrubbing ? scrubValue : hrvMs;

  /// The scrub's value; at the end it is the last reading.
  double? get scrubValue {
    if (scrubIndex.value == null) return null;
    if (scrubAtEnd.value) return _chart.isEmpty ? null : _chart.last.value;
    return scrubBucket?.average;
  }

  /// The band chip for the value the hero draws.
  HrvBand? get band => bandFor(readingValue);

  /// The band chip for a value. The threshold rule is shared through
  /// [normalZone]; this page only names the above edge for its chip.
  HrvBand? bandFor(double? value) => switch (normalZone(value, _hrvSignal)) {
    NormalZone.low => HrvBand.low,
    NormalZone.normal => HrvBand.normal,
    NormalZone.high => HrvBand.above,
    null => null,
  };

  /// Picks a strip day and reloads it. A future day is ignored.
  Future<void> selectDay(String dayKey) async {
    final valid = validDayKey(dayKey);
    if (valid == null || valid.compareTo(todayDayKey(now: _now())) > 0) return;
    if (valid == selectedDayKey.value && status.value == LoadStatus.ready) {
      return;
    }
    selectedDayKey.value = valid;
    await load();
  }

  /// Retries the failed day. The offline banner's Retry sends the same read.
  Future<void> retry() => load();

  /// The scrub moved to [fraction] of the night, 0 to 1.
  void startScrub(double fraction) {
    _lastScrubTick = null;
    _scrubTo(fraction);
  }

  /// Follows the finger, with a tick for each new bucket it reaches.
  void moveScrub(double fraction) {
    final before = scrubIndex.value;
    _scrubTo(fraction);
    final after = scrubIndex.value;
    if (before == null || after == null || before == after) return;
    final now = _elapsed();
    final last = _lastScrubTick;
    if (last != null && now - last < scrubTickGap) return;
    _lastScrubTick = now;
    AppHaptics.selection();
  }

  /// Moves the scrub [step] measured buckets, from the last one when nothing
  /// is being read; for a chart read without a finger on it.
  void stepScrub(int step) {
    if (_buckets.isEmpty) return;
    final last = _buckets.length - 1;
    scrubAtEnd.value = false;
    scrubIndex.value = ((scrubIndex.value ?? last) + step).clamp(0, last);
  }

  /// Stops scrubbing; the hero goes back to the day's reading.
  void endScrub() {
    scrubIndex.value = null;
    scrubAtEnd.value = false;
  }

  YourNormalSignal? get _hrvSignal => normal.value?.signal('hrv');

  /// The day key, or null when it is not a date.
  static String? validDayKey(String? dayKey) {
    if (dayKey == null) return null;
    try {
      dayKeyToDate(dayKey);
      return dayKey;
    } on FormatException {
      return null;
    }
  }

  void _setChart(List<HealthSample> samples, SleepDay? sleep) {
    final session = sleep?.main;
    _chartFrom = session?.startedAt;
    _chartTo = session?.endedAt;
    final points = <HrvChartPoint>[];
    for (final sample in samples) {
      if (sample.metric != HealthSeries.hrv) continue;
      final from = _chartFrom;
      final to = _chartTo;
      if (from != null && sample.sampledAt.isBefore(from)) continue;
      if (to != null && sample.sampledAt.isAfter(to)) continue;
      points.add(HrvChartPoint(at: sample.sampledAt, value: sample.value));
    }
    _chart = points;
    _buckets = _bucketPoints(points);
  }

  /// Folds the line into five minute buckets aligned to the IST wall clock,
  /// so 02:55 to 03:00 is one bucket whatever the phone timezone is.
  List<HrvScrubBucket> _bucketPoints(List<HrvChartPoint> points) {
    final buckets = <HrvScrubBucket>[];
    DateTime? start;
    DateTime? end;
    DateTime? at;
    double sum = 0;
    var count = 0;

    void flush(
      DateTime start,
      DateTime end,
      double sum,
      int count,
      DateTime at,
    ) {
      buckets.add(
        HrvScrubBucket(start: start, end: end, average: sum / count, at: at),
      );
    }

    for (final point in points) {
      final bucketStart = _bucketStartOf(point.at);
      if (start == null || bucketStart != start) {
        final heldStart = start;
        final heldEnd = end;
        final heldAt = at;
        if (heldStart != null && heldEnd != null && heldAt != null) {
          flush(heldStart, heldEnd, sum, count, heldAt);
        }
        start = bucketStart;
        end = bucketStart.add(const Duration(minutes: scrubBucketMinutes));
        sum = 0;
        count = 0;
      }
      sum += point.value;
      count++;
      at = point.at;
    }
    final heldStart = start;
    final heldEnd = end;
    final heldAt = at;
    if (heldStart != null && heldEnd != null && heldAt != null) {
      flush(heldStart, heldEnd, sum, count, heldAt);
    }
    return buckets;
  }

  DateTime _bucketStartOf(DateTime instant) {
    final wall = istWallClock(instant);
    final minute = wall.minute - wall.minute % scrubBucketMinutes;
    final wallStart = DateTime.utc(
      wall.year,
      wall.month,
      wall.day,
      wall.hour,
      minute,
    );
    return wallStart.subtract(const Duration(seconds: istOffsetSec));
  }

  void _scrubTo(double fraction) {
    if (_buckets.isEmpty) {
      scrubIndex.value = null;
      scrubAtEnd.value = false;
      return;
    }
    final from = chartFrom;
    final to = chartTo;
    if (from == null || to == null || !to.isAfter(from)) {
      scrubIndex.value = 0;
      scrubAtEnd.value = false;
      return;
    }
    final raw = fraction.isNaN ? 0.0 : fraction.clamp(0.0, 1.0);
    final span = to.difference(from).inMicroseconds;
    final instant = from.add(Duration(microseconds: (span * raw).round()));
    final last = _chart.last.at;
    if (!instant.isBefore(last)) {
      scrubIndex.value = _buckets.length - 1;
      scrubAtEnd.value = true;
      return;
    }
    scrubAtEnd.value = false;
    scrubIndex.value = _nearestBucket(instant);
  }

  /// The bucket whose reading is closest to [instant], the earlier one on a
  /// tie, so a touch in a gap reads a value that was measured.
  int _nearestBucket(DateTime instant) {
    var index = 0;
    var nearest = _buckets.first.at.difference(instant).abs();
    for (var i = 1; i < _buckets.length; i++) {
      final distance = _buckets[i].at.difference(instant).abs();
      if (distance >= nearest) break;
      index = i;
      nearest = distance;
    }
    return index;
  }

  Future<void> _readNotes(String dayKey, int generation) async {
    try {
      final read = await _notes.fetchDay(dayKey);
      if (generation != _generation) return;
      dayNotes.value = read;
    } catch (error) {
      AppLogger.instance.log(
        'HRV note read failed',
        tag: 'hrv_detail',
        error: error,
      );
    }
  }

  Future<void> _readLastSavedAt() async {
    try {
      lastSavedAt.value = await _auth.readLastFetchAt();
    } catch (error) {
      AppLogger.instance.log(
        'HRV saved stamp read failed',
        tag: 'hrv_detail',
        error: error,
      );
    }
  }

  Future<void> _readStrip(int generation) async {
    final keys = stripDayKeys;
    try {
      final days = await _metrics.fetchRange(from: keys.first, to: keys.last);
      if (generation != _generation) return;
      final bands = <String, ReadinessBand?>{};
      for (final day in days) {
        bands[day.dayKey] = day.readinessBand;
      }
      _stripBands.assignAll(bands);
    } catch (error) {
      AppLogger.instance.log(
        'HRV strip read failed',
        tag: 'hrv_detail',
        error: error,
      );
    }
  }
}
