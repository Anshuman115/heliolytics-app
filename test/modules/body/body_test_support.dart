import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/models/compact_series_packet.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/hr_detail.dart';
import 'package:heliolytics/data/models/your_normal.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/your_normal_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/body/controllers/body_controller.dart';

const String bodyDay = '2026-11-30';

/// The server note line for this screen's data-note state.
DayNotes bodyNotes() => const DayNotes(
  dayKey: bodyDay,
  notes: {'day-details.body': 'five off'},
);

/// 10:00 IST on Monday 30 November 2026.
DateTime bodyNow() => DateTime.utc(2026, 11, 30, 4, 30);

DateTime _ist(int hour, int minute) =>
    DateTime.utc(2026, 11, 30, hour, minute).subtract(
      const Duration(hours: 5, minutes: 30),
    );

class _MockDailyMetrics extends Mock implements DailyMetricsService {}

class _MockSeries extends Mock implements MetricSeriesService {}

class _MockYourNormal extends Mock implements YourNormalService {}

class _MockNotes extends Mock implements NotesService {}

class _MockAuthStorage extends Mock implements AuthKeyStorage {}

class _MockBandSession extends Mock implements BandSessionService {}

class _MockSync extends Mock implements SyncOrchestratorService {}

/// The real live service with the strap stream replaced by the test's state.
class FakeLiveHr extends LiveHrService {
  FakeLiveHr() : super(band: _MockBandSession());

  int starts = 0;
  int stops = 0;

  @override
  Future<void> startMonitoring() async {
    starts++;
  }

  @override
  Future<void> stopMonitoring() async {
    stops++;
    state.value = const LiveHrState();
  }

  void set(LiveHrState next) => state.value = next;
}

/// Builds the Body data for one OpenPencil state over mock services.
class BodyFixture {
  final _MockDailyMetrics _metrics = _MockDailyMetrics();
  final _MockSeries _series = _MockSeries();
  final _MockYourNormal _normal = _MockYourNormal();

  /// The server does not serve your normal yet (its no-such-route 404).
  bool normalUnserved = false;
  final _MockNotes _notes = _MockNotes();
  final _MockAuthStorage _auth = _MockAuthStorage();
  final _MockSync _sync = _MockSync();
  final FakeLiveHr liveHr = FakeLiveHr();

  DailyMetricsService get metricsService => _metrics;
  MetricSeriesService get seriesService => _series;
  YourNormalService get normalService => _normal;
  NotesService get notesService => _notes;
  AuthKeyStorage get authStorage => _auth;
  SyncOrchestratorService get sync => _sync;

  bool _pending = false;
  bool _fails = false;
  bool _notesFail = false;
  bool _emptyDay = false;
  HrDetail? _detail;
  YourNormal? _bands;
  LiveHrState _live = const LiveHrState();
  bool _priorSample = false;
  DayMetric? _day;

  void latest({
    bool spots = false,
    bool emptySpots = false,
    bool minute = true,
    bool spo2 = true,
    bool settled = true,
    bool fourOff = false,
  }) {
    _day = _dayMetric(spo2: spo2, fourOff: fourOff);
    _bands = _normalDay(settled: settled, fourOff: fourOff);
    _detail = _hrDetail(
      minute: minute,
      spots: emptySpots ? const [] : (spots ? _spots : null),
    );
  }

  void spotReadings() => latest(spots: true);

  void noSpotReadings() => latest(emptySpots: true);

  void resting() {
    _day = _dayMetric();
    _bands = _normalDay();
    _detail = const HrDetail();
  }

  void noData() {
    _day = const DayMetric(
      dayKey: bodyDay,
      respRate: 14.2,
      spo2Avg: 97,
      spo2Samples: 5,
      skinTempDeviationC: 0.1,
    );
    _bands = _normalDay();
    _detail = const HrDetail();
  }

  void outOfRange() => latest(fourOff: true);

  void spo2Missing() => latest(spo2: false);

  void baseline() => latest(settled: false);

  void emptyDay() {
    _emptyDay = true;
    _day = null;
    _detail = const HrDetail();
    _bands = _normalDay();
  }

  /// Makes every later window read fail.
  void failWindow() => when(
    () => _series.fetchHrDetail(
      bodyDay,
      detailFrom: any(named: 'detailFrom'),
      detailTo: any(named: 'detailTo'),
    ),
  ).thenThrow(StateError('offline'));

  void hrDetail({bool points = true}) {
    latest();
    _detail = _hrDetail(windowPoints: points);
    _detailView = true;
  }

  bool _detailView = false;

  void loading() {
    _pending = true;
  }

  void error() {
    _fails = true;
  }

  /// The notes request fails while the day request still succeeds.
  void notesFail() {
    _notesFail = true;
  }

  void setLive(LiveHrState state) => _live = state;

  /// A run that saw a sample and then lost the strap.
  void strapLost() {
    _live = const LiveHrState(
      phase: LiveHrPhase.idle,
      errorMessage: 'Strap disconnected. Live heart rate stopped.',
    );
    _priorSample = true;
  }

  /// A run that never produced a sample.
  void startFailed([String reason = liveHrStartFailedMessage]) {
    _live = LiveHrState(phase: LiveHrPhase.idle, errorMessage: reason);
    _priorSample = false;
  }

  BodyController put() {
    if (_pending) {
      final pending = Completer<List<DayMetric>>();
      when(
        () => _metrics.fetchRange(
          from: shiftDayKey(bodyDay, -29),
          to: bodyDay,
        ),
      ).thenAnswer((_) => pending.future);
    } else if (_fails) {
      when(
        () => _metrics.fetchRange(
          from: shiftDayKey(bodyDay, -29),
          to: bodyDay,
        ),
      ).thenThrow(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/daily-metrics',
        ),
      );
    } else {
      when(
        () => _metrics.fetchRange(
          from: shiftDayKey(bodyDay, -29),
          to: bodyDay,
        ),
      ).thenAnswer(
        (_) async => _emptyDay
            ? const <DayMetric>[]
            : [..._history(), if (_day case final day?) day],
      );
    }
    when(() => _series.fetchHrDetail(bodyDay)).thenAnswer(
      (_) async => _detail ?? const HrDetail(),
    );
    when(
      () => _series.fetchHrDetail(
        bodyDay,
        detailFrom: any(named: 'detailFrom'),
        detailTo: any(named: 'detailTo'),
      ),
    ).thenAnswer((_) async => _detail ?? const HrDetail());
    when(() => _normal.fetchDay(bodyDay)).thenAnswer((_) async {
      if (normalUnserved) {
        throw const ApiException(
          type: ApiFailureType.notFound,
          path: '/api/your-normal',
          code: ApiException.unservedRouteCode,
          message: 'no such route',
        );
      }
      return _bands ?? _normalDay();
    });
    when(() => _auth.readMac()).thenAnswer(
      (_) async => 'AA:BB:CC:DD:A3:F2',
    );
    when(() => _auth.readLastFetchAt()).thenAnswer(
      (_) async => bodyNow().subtract(const Duration(minutes: 12)),
    );
    when(() => _auth.readBattery()).thenAnswer((_) async => 84);
    when(() => _sync.manualSync()).thenAnswer((_) async => const SyncNothingNew());
    when(() => _notes.fetchDay(bodyDay)).thenAnswer((_) async {
      if (_notesFail) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/notes',
        );
      }
      return bodyNotes();
    });

    final controller = BodyController(
      dayKey: bodyDay,
      metrics: _metrics,
      series: _series,
      normal: _normal,
      notes: _notes,
      auth: _auth,
      liveHr: liveHr,
      sync: _sync,
      now: bodyNow,
    );
    if (_priorSample) {
      liveHr.set(const LiveHrState(phase: LiveHrPhase.fresh, bpm: 74));
    }
    Get.put(controller);
    liveHr.set(_live);
    if (_detailView) controller.detailMode.value = true;
    return controller;
  }

  DayMetric _dayMetric({bool spo2 = true, bool fourOff = false}) => DayMetric(
    dayKey: bodyDay,
    respRate: fourOff ? 16.1 : 14.2,
    spo2Avg: spo2 ? 97 : null,
    spo2Samples: spo2 ? 5 : 0,
    restingHr: fourOff ? 62 : 54,
    hrvRmssd: fourOff ? 31 : 52,
    skinTempDeviationC: fourOff ? 0.7 : 0.1,
    stressAvg: 32,
  );

  YourNormal _normalDay({bool settled = true, bool fourOff = false}) {
    final hrv = fourOff ? 31.0 : 52.0;
    final rhr = fourOff ? 62.0 : 54.0;
    final breath = fourOff ? 16.1 : 14.2;
    final temp = fourOff ? 0.7 : 0.1;
    return YourNormal(
      dayKey: bodyDay,
      baseline: YourNormalBaseline(
        nights: settled ? 14 : 3,
        of: 14,
      ),
      signals: [
        // While the baseline builds, the two night signals have no band yet.
        _signal('hrv', hrv, settled ? 44 : null, settled ? 68 : null),
        _signal('rhr', rhr, settled ? 49 : null, settled ? 58 : null),
        _signal('breath', breath, 13.4, 15.2),
        _signal('temp', temp, -0.3, 0.4),
      ],
    );
  }

  YourNormalSignal _signal(
    String id,
    double today,
    double? low,
    double? high,
  ) => YourNormalSignal(id: id, today: today, low: low, high: high);

  List<DayMetric> _history() => [
    for (var i = 29; i >= 1; i--)
      DayMetric(
        dayKey: shiftDayKey(bodyDay, -i),
        hrvRmssd: 52 + (i % 3),
        restingHr: 54,
        respRate: 14.2,
        spo2Avg: 97,
        spo2Samples: 5,
        skinTempDeviationC: 0.1,
        stressAvg: 32,
      ),
  ];
}

List<SpotReading> get _spots => [
  SpotReading(
    kind: SpotReadingKind.heartRate,
    sampledAt: _ist(9, 14),
    value: 72,
    unit: 'bpm',
    source: '0x02',
  ),
  SpotReading(
    kind: SpotReadingKind.stress,
    sampledAt: _ist(15, 2),
    value: 34,
    unit: 'score',
    source: '0x12',
  ),
  SpotReading(
    kind: SpotReadingKind.heartRate,
    sampledAt: _ist(21, 40),
    value: 64,
    unit: 'bpm',
    source: '0x02',
  ),
];

HrDetail _hrDetail({
  bool minute = true,
  bool windowPoints = true,
  List<SpotReading>? spots,
}) {
  final start = _ist(0, 0);
  return HrDetail(
    days: minute
        ? [
            CompactSeriesPacket(
              dayKey: bodyDay,
              startTime: start,
              offsets: [for (var i = 0; i < 24; i++) i * 3600],
              values: [
                53,
                53,
                53,
                56,
                60,
                73,
                89,
                83,
                56,
                53,
                58,
                67,
                76,
                66,
                56,
                60,
                86,
                142,
                103,
                72,
                58,
                53,
                53,
                55,
              ],
            ),
          ]
        : const [],
    latest: HrReading(bpm: 68, sampledAt: _ist(14, 32), source: '0x57'),
    minuteSummary: minute
        ? const HrMinuteSummary(
            avgBpm: 68,
            minBpm: 53,
            maxBpm: 142,
            pointCount: 964,
          )
        : null,
    secondBySecond: windowPoints
        ? HrSecondBySecond(
            from: _ist(10, 20),
            to: _ist(10, 30),
            maxBpm: 131,
            minBpm: 88,
            points: [
              HrPoint(bpm: 88, sampledAt: _ist(10, 20)),
              HrPoint(bpm: 104, sampledAt: _ist(10, 23)),
              HrPoint(bpm: 121, sampledAt: _ist(10, 25)),
              HrPoint(bpm: 131, sampledAt: _ist(10, 27)),
              HrPoint(bpm: 110, sampledAt: _ist(10, 29)),
              HrPoint(bpm: 96, sampledAt: _ist(10, 30)),
            ],
          )
        : null,
    spotReadings: spots,
  );
}
