import 'dart:async';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/formatters.dart';
import 'package:heliolytics/core/utils/stress_zones.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/hr_detail.dart';
import 'package:heliolytics/data/models/hr_sample.dart';
import 'package:heliolytics/data/models/your_normal.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/your_normal_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/core/sync/manual_sync_prompt.dart';

/// The Body states OpenPencil draws.
enum BodyPageState {
  latest,
  live,
  connecting,
  startFailed,
  strapLost,
  resting,
  noData,
  outOfRange,
  emptyDay,
  loading,
  error,
  baseline,
  spo2Missing,
  hrDetail,
  spotReadings,
  noSpotReadings,
  noSecondBySecondData,
}

/// The six vital tiles, in the order OpenPencil draws them.
enum BodyVital { breath, spo2, rhr, hrv, temp, stress }

/// What the vital tile's caption says. The copy belongs to the view.
/// [measured] is a reading no personal band judges.
enum BodyVitalStatus { missing, baseline, measured, within, high, low }

/// What the vitals add up to, by the rule the Today Body card uses.
enum BodyVitalsSummary { off, missing, baseline, inRange }

/// One vital tile's numbers and status.
class BodyVitalValue {
  const BodyVitalValue({
    required this.vital,
    required this.value,
    required this.status,
  });

  final BodyVital vital;

  /// The formatted number, or null when the day has no reading.
  final String? value;
  final BodyVitalStatus status;

  bool get hasReading => value != null;
}

/// Day details › Body: the latest or live heart rate, the day's vitals
/// against the user's own bands, the minute chart and its second-by-second
/// detail, and the manual spot readings.
class BodyController extends GetxController {
  BodyController({
    required this.dayKey,
    required DailyMetricsService metrics,
    required MetricSeriesService series,
    required YourNormalService normal,
    required NotesService notes,
    required AuthKeyStorage auth,
    required LiveHrService liveHr,
    required SyncOrchestratorService sync,
    DateTime Function()? now,
  }) : _metrics = metrics,
       _series = series,
       _normal = normal,
       _notes = notes,
       _auth = auth,
       _liveHr = liveHr,
       _sync = sync,
       _now = now ?? DateTime.now;

  static const String rhrSignalId = 'rhr';
  static const String hrvSignalId = 'hrv';
  static const String breathSignalId = 'breath';
  static const String tempSignalId = 'temp';

  /// The ten-minute window a chart tap asks the server for.
  static const Duration windowLength = Duration(minutes: 10);

  /// This screen's handwritten note slot.
  static const String noteSlot = 'day-details.body';

  static final DateFormat _titleFormat = DateFormat('EEE d MMM');

  /// The day this page shows.
  final String dayKey;

  final DailyMetricsService _metrics;
  final MetricSeriesService _series;
  final YourNormalService _normal;
  final NotesService _notes;
  final AuthKeyStorage _auth;
  final LiveHrService _liveHr;
  final SyncOrchestratorService _sync;
  final DateTime Function() _now;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<DayMetric> day = Rxn<DayMetric>();

  /// The 30 nights ending on [dayKey], for the overnight baseline card.
  final RxList<DayMetric> nights = <DayMetric>[].obs;

  final Rxn<YourNormal> normal = Rxn<YourNormal>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();
  final Rxn<HrDetail> detail = Rxn<HrDetail>();
  final RxBool detailMode = false.obs;

  /// The second-by-second window is being read, or its read failed.
  final RxBool detailLoading = false.obs;
  final RxBool detailFailed = false.obs;
  final Rx<LiveHrState> live = Rx<LiveHrState>(const LiveHrState());
  final RxnString strapSuffix = RxnString();
  final Rxn<DateTime> syncedAt = Rxn<DateTime>();
  final RxnInt batteryPercent = RxnInt();

  /// The handwritten note line for this screen's slot, or null.
  String? get note => dayNotes.value?.text(noteSlot);

  DateTime? _detailFrom;

  /// Bumped by every day load and every detail request. A detail reply from
  /// an older request is dropped so it never replaces a newer one; a day
  /// load is dropped only by a newer day load.
  int _hrGeneration = 0;
  int _loadGeneration = 0;
  bool _sawLiveSample = false;
  Worker? _liveWorker;

  /// False when the page opened over a run it must leave on: a workout's, or
  /// the Body page's of another day.
  bool _startedLive = false;

  @override
  void onInit() {
    super.onInit();
    _liveWorker = ever(_liveHr.state, _onLiveChanged);
    live.value = _liveHr.state.value;
    if (live.value.bpm != null) _sawLiveSample = true;
    _startedLive = !live.value.isMonitoring;
    unawaited(_liveHr.startMonitoring());
    unawaited(load());
  }

  @override
  void onClose() {
    _liveWorker?.dispose();
    if (_startedLive) unawaited(_liveHr.stopMonitoring());
    super.onClose();
  }

  /// Loads the day, the heart-rate detail, the user's bands and the phone's
  /// strap state.
  Future<void> load() async {
    status.value = LoadStatus.loading;
    day.value = null;
    nights.clear();
    normal.value = null;
    dayNotes.value = null;
    detail.value = null;
    detailMode.value = false;
    detailLoading.value = false;
    detailFailed.value = false;
    _detailFrom = null;
    final generation = ++_loadGeneration;
    final detailGeneration = ++_hrGeneration;
    final device = await Future.wait<Object?>([
      _readStrapSuffix(),
      _readSyncedAt(),
      _readBattery(),
    ]);
    strapSuffix.value = device[0] as String?;
    syncedAt.value = device[1] as DateTime?;
    batteryPercent.value = device[2] as int?;
    try {
      final responses = await Future.wait<Object?>(
        [
          _metrics.fetchRange(from: shiftDayKey(dayKey, -29), to: dayKey),
          _series.fetchHrDetail(dayKey),
          // Your normal is a later milestone's route: until the server serves
          // it, the page shows no normal bands instead of failing.
          unlessUnserved<YourNormal?>(() => _normal.fetchDay(dayKey), null),
          _fetchNotes(),
        ],
        eagerError: true,
      );
      if (generation != _loadGeneration) return;
      final days = responses[0]! as List<DayMetric>;
      if (detailGeneration == _hrGeneration) {
        detail.value = responses[1]! as HrDetail;
      }
      normal.value = responses[2] as YourNormal?;
      dayNotes.value = responses[3] as DayNotes?;
      final byKey = <String, DayMetric>{
        for (final entry in days) entry.dayKey: entry,
      };
      day.value = byKey[dayKey];
      nights.assignAll([
        for (var i = 29; i >= 0; i--)
          if (byKey[shiftDayKey(dayKey, -i)] case final entry?) entry,
      ]);
      status.value = LoadStatus.ready;
    } catch (_) {
      if (generation != _loadGeneration) return;
      status.value = LoadStatus.failed;
    }
  }

  /// Connects the strap, then reloads the day whatever the run reports.
  Future<void> syncNow() => manualSync.run(load);

  /// The busy and failure state of "Sync now".
  late final ManualSync manualSync = ManualSync(_sync);

  /// Starts the live heart-rate run, or retries after a failed start.
  void startLive() {
    _liveHr.endOwnerHold();
    unawaited(_liveHr.startMonitoring());
  }

  /// Asks for the ten-minute window that starts at [from]'s minute.
  Future<void> openDetailAt(DateTime from) async {
    final start = DateTime.utc(
      from.year,
      from.month,
      from.day,
      from.hour,
      from.minute,
    );
    detailMode.value = true;
    _detailFrom = start;
    await _loadDetail();
  }

  /// Reads the window again after a failed read.
  Future<void> retryDetail() => _loadDetail();

  /// Returns to the day's minute chart.
  Future<void> closeDetail() async {
    detailMode.value = false;
    _detailFrom = null;
    await _loadDetail();
  }

  /// The page state OpenPencil names, from the loaded data.
  BodyPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return BodyPageState.loading;
      case LoadStatus.failed:
        return BodyPageState.error;
      case LoadStatus.ready:
        break;
    }
    final phase = live.value;
    if (phase.isConnecting || phase.isWaiting) return BodyPageState.connecting;
    if (phase.isLive) return BodyPageState.live;
    if (!phase.isMonitoring && phase.errorMessage != null) {
      return _sawLiveSample
          ? BodyPageState.strapLost
          : BodyPageState.startFailed;
    }
    if (day.value == null) return BodyPageState.emptyDay;
    if (detailMode.value) {
      final window = detail.value?.secondBySecond;
      // While a read runs or after it failed, a held window is another one.
      if (detailLoading.value ||
          detailFailed.value ||
          window == null ||
          window.points.isEmpty) {
        return BodyPageState.noSecondBySecondData;
      }
      return BodyPageState.hrDetail;
    }
    final bands = normal.value;
    if (bands != null && !bands.baseline.isSettled) {
      return BodyPageState.baseline;
    }
    if (latestBpm == null && minuteSamples.isEmpty) {
      return day.value?.restingHr != null
          ? BodyPageState.resting
          : BodyPageState.noData;
    }
    if (offCount > 0) return BodyPageState.outOfRange;
    if (!_hasSpo2) return BodyPageState.spo2Missing;
    final spots = detail.value?.spotReadings;
    if (spots != null) {
      return spots.isEmpty
          ? BodyPageState.noSpotReadings
          : BodyPageState.spotReadings;
    }
    return BodyPageState.latest;
  }

  /// The big number: live, the latest recorded reading, or the resting value.
  int? get hrBpm {
    final running = live.value;
    if (running.isLive) return running.bpm;
    return latestBpm ?? _dayRestingHr;
  }

  /// The latest heart-rate sample the server holds.
  int? get latestBpm => detail.value?.latest?.bpm ?? _lastMinuteBpm;

  DateTime? get latestAt =>
      detail.value?.latest?.sampledAt ?? _lastMinuteSample?.sampledAt;

  int? get _dayRestingHr => day.value?.restingHr?.round();

  /// The day's minute samples, oldest first.
  List<HeartRateSample> get minuteSamples =>
      detail.value?.minuteSamples ?? const <HeartRateSample>[];

  HeartRateSample? get _lastMinuteSample {
    final samples = minuteSamples;
    return samples.isEmpty ? null : samples.last;
  }

  int? get _lastMinuteBpm => _lastMinuteSample?.bpm;

  int? get minuteAvg => detail.value?.minuteSummary?.avgBpm;
  int? get minuteMin => detail.value?.minuteSummary?.minBpm;
  int? get minuteMax => detail.value?.minuteSummary?.maxBpm;
  int? get minutePointCount => detail.value?.minuteSummary?.pointCount;

  /// The second-by-second window, when the server returned one.
  HrSecondBySecond? get detailWindow => detail.value?.secondBySecond;

  /// The spot readings server-side; null when the field is not served yet.
  List<SpotReading>? get spotReadings => detail.value?.spotReadings;

  bool get _hasSpo2 => day.value?.hasMeasuredSpo2 ?? false;

  /// The six vital tiles, in OpenPencil order.
  List<BodyVitalValue> get vitals => [
    _vital(BodyVital.breath, day.value?.respRate, breathSignalId, decimals: 1),
    _vital(BodyVital.spo2, _hasSpo2 ? day.value?.spo2Avg : null, null),
    _vital(BodyVital.rhr, day.value?.restingHr, rhrSignalId),
    _vital(BodyVital.hrv, day.value?.hrvRmssd, hrvSignalId),
    _vital(
      BodyVital.temp,
      day.value?.skinTempDeviationC,
      tempSignalId,
      decimals: 1,
      signed: true,
    ),
    _vital(BodyVital.stress, day.value?.stressAvg, null),
  ];

  /// The stress tile's zone, from the served zone edges.
  StressZone? get stressZone {
    final value = day.value?.stressAvg;
    return value == null ? null : stressZoneOf(value);
  }

  /// Vitals that have a reading.
  int get vitalReadingCount => vitals.where((v) => v.hasReading).length;

  /// The six tiles OpenPencil draws.
  int get vitalCount => BodyVital.values.length;

  /// Only a reading with a band counts as in range.
  BodyVitalsSummary get vitalsSummary {
    if (offCount > 0) return BodyVitalsSummary.off;
    final statuses = {for (final vital in vitals) vital.status};
    if (statuses.contains(BodyVitalStatus.missing)) {
      return BodyVitalsSummary.missing;
    }
    if (statuses.contains(BodyVitalStatus.baseline)) {
      return BodyVitalsSummary.baseline;
    }
    return BodyVitalsSummary.inRange;
  }

  /// Signals outside the user's own band; the four overnight signals only.
  int get offCount => vitals
      .where(
        (v) => v.status == BodyVitalStatus.high || v.status == BodyVitalStatus.low,
      )
      .length;

  /// How many of the baseline nights are scored, capped to its total.
  int get baselineNights {
    final baseline = normal.value?.baseline;
    if (baseline == null) return 0;
    return baseline.nights.clamp(0, baseline.of);
  }

  int get baselineTotal => normal.value?.baseline.of ?? 0;

  /// The 30-night average HRV for the resting state's baseline card.
  double? get overnightHrv => _averageHrv;

  double? get overnightRhr => _averageRhr;

  /// Nights with an HRV reading inside the 30 nights.
  int get overnightNights => nights.where((n) => n.hrvRmssd != null).length;

  double? get _averageHrv {
    var sum = 0.0;
    var count = 0;
    for (final night in nights) {
      final value = night.hrvRmssd;
      if (value == null) continue;
      sum += value;
      count++;
    }
    return count == 0 ? null : sum / count;
  }

  double? get _averageRhr {
    var sum = 0.0;
    var count = 0;
    for (final night in nights) {
      final value = night.restingHr;
      if (value == null) continue;
      sum += value;
      count++;
    }
    return count == 0 ? null : sum / count;
  }

  /// `Mon 30 Nov`.
  String get title {
    try {
      return _titleFormat.format(dayKeyToDate(dayKey));
    } on FormatException {
      return dayKey;
    }
  }

  /// The last four characters of the saved strap MAC.
  String? get strapCode => strapSuffix.value;

  /// How long ago the strap fetch finished, for the footer's sync caption.
  Duration? get syncAge {
    final at = syncedAt.value;
    return at == null ? null : _now().toUtc().difference(at.toUtc());
  }

  void _onLiveChanged(LiveHrState next) {
    if (next.bpm != null) _sawLiveSample = true;
    live.value = next;
  }

  BodyVitalValue _vital(
    BodyVital vital,
    double? value,
    String? signalId, {
    int decimals = 0,
    bool signed = false,
  }) {
    if (value == null) {
      return BodyVitalValue(
        vital: vital,
        value: null,
        status: BodyVitalStatus.missing,
      );
    }
    final text = _formatNumber(value, decimals: decimals, signed: signed);
    if (signalId == null) {
      return BodyVitalValue(
        vital: vital,
        value: text,
        status: BodyVitalStatus.measured,
      );
    }
    final signal = normal.value?.signal(signalId);
    if (signal == null || !signal.hasBand) {
      return BodyVitalValue(
        vital: vital,
        value: text,
        status: BodyVitalStatus.baseline,
      );
    }
    final status = value < signal.low!
        ? BodyVitalStatus.low
        : value > signal.high!
        ? BodyVitalStatus.high
        : BodyVitalStatus.within;
    return BodyVitalValue(vital: vital, value: text, status: status);
  }

  static String _formatNumber(
    double value, {
    required int decimals,
    bool signed = false,
  }) => signed
      ? formatSigned(value, decimals)
      : value.toStringAsFixed(decimals);

  /// The day's note lines; a failed fetch logs and leaves the notes empty.
  /// It never fails the screen.
  Future<DayNotes?> _fetchNotes() async {
    try {
      return await _notes.fetchDay(dayKey);
    } catch (error) {
      AppLogger.instance.log('Body notes failed', tag: 'body', error: error);
      return null;
    }
  }

  Future<void> _loadDetail() async {
    final from = _detailFrom;
    final generation = ++_hrGeneration;
    detailLoading.value = true;
    detailFailed.value = false;
    try {
      final payload = await _series.fetchHrDetail(
        dayKey,
        detailFrom: from,
        detailTo: from?.add(windowLength),
      );
      if (generation != _hrGeneration) return;
      detail.value = payload;
    } catch (error) {
      if (generation != _hrGeneration) return;
      AppLogger.instance.log('Body detail failed', tag: 'body', error: error);
      detailFailed.value = true;
    }
    detailLoading.value = false;
  }

  Future<String?> _readStrapSuffix() async {
    try {
      final mac = await _auth.readMac();
      if (mac == null) return null;
      final hex = mac.replaceAll(':', '');
      return hex.length <= 4 ? hex : hex.substring(hex.length - 4);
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

  Future<DateTime?> _readSyncedAt() async {
    try {
      return await _auth.readLastFetchAt();
    } catch (_) {
      return null;
    }
  }
}
