import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/recovery_baseline.dart';
import 'package:heliolytics/app/data/models/strap_readiness.dart';
import 'package:heliolytics/app/data/models/verdict.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/modules/recovery/controllers/recovery_controller.dart';

class _MockDailyMetricsService extends Mock implements DailyMetricsService {}

const String _dayKey = '2026-11-30';

const RecoveryBaseline _baseline = RecoveryBaseline(
  average: 71,
  nightsScored: 26,
);

const StrapReadiness _strap = StrapReadiness(
  dayKey: _dayKey,
  score: 91,
  sleepHrvMs: 62,
  sleepRhrBpm: 66,
  components: StrapReadinessComponents(
    hrv: 89,
    skinTemp: 100,
    restingHr: 86,
    breathing: 100,
  ),
);

const List<ReadinessContributor> _contributors = [
  ReadinessContributor(name: 'hrv', value: 52, delta: 6),
  ReadinessContributor(name: 'sleeping_hr', value: 54, delta: -3),
  ReadinessContributor(name: 'resp_rate', value: 14.2, delta: 0.1),
  ReadinessContributor(name: 'sleep', value: 86, delta: 9),
];

DayMetric _day({
  int? readiness = 78,
  ReadinessBand? band = ReadinessBand.good,
  Verdict? verdict = Verdict.push,
  ReadinessStatus? readinessStatus = ReadinessStatus.scored,
  int baselineNights = 26,
  List<String> flags = const [],
  List<ReadinessContributor> contributors = _contributors,
  RecoveryBaseline? baseline = _baseline,
  StrapReadiness? strap = _strap,
  double? hrv = 52,
  double? restingHr = 54,
  double? respRate = 14.2,
  int? sleepMins = 432,
  int? sleepScore = 86,
}) => DayMetric(
  dayKey: _dayKey,
  readiness: readiness,
  readinessBand: band,
  verdict: verdict,
  readinessComponents: readinessStatus == null
      ? null
      : ReadinessComponents(
          status: readinessStatus,
          baselineNights: baselineNights,
          flags: flags,
          contributors: contributors,
        ),
  recoveryBaseline: baseline,
  strapReadiness: strap,
  hrvRmssd: hrv,
  restingHr: restingHr,
  respRate: respRate,
  sleepMins: sleepMins,
  sleepScore: sleepScore,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _MockDailyMetricsService service;

  setUp(() {
    service = _MockDailyMetricsService();
  });

  RecoveryController newController() =>
      RecoveryController(service, dayKey: _dayKey);

  group('Pen states', () {
    test('both: our score and the strap estimate are shown apart', () async {
      when(() => service.fetchDay(_dayKey)).thenAnswer((_) async => _day());
      final controller = newController();

      await controller.load();

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.state, RecoveryState.scored);
      expect(controller.strapState, StrapReadState.both);
      expect(controller.dayLabel, 'Mon 30 Nov');
      expect(controller.heroValue, '78');
      expect(controller.verdictLabel, 'Push');
      expect(controller.note, 'sleep carried you');
      expect(controller.contributors.map((row) => row.label), [
        'HRV',
        'Resting HR',
        'Breath',
        'Sleep',
      ]);
      expect(controller.contributors.map((row) => row.value), [
        '52 ms',
        '54 bpm',
        '14.2',
        '86',
      ]);
      expect(controller.contributors.map((row) => row.delta), [
        '+6',
        '−3',
        '+0.1',
        '+9',
      ]);
      expect(controller.baselineAverageText, '71 avg');
      expect(controller.baselineCenterText, 'Baseline 71');
      expect(controller.baselineNightsText, '26 nights scored.');
      expect(controller.todayText, 'Today 78');
      expect(controller.learningDaysText, isNull);
      expect(controller.rawSignals, isEmpty);
      expect(controller.strapRead!.score, 91);
      expect(controller.strapRead!.scores.map((row) => row.value), [
        '89',
        '100',
        '86',
        '100',
      ]);
      expect(controller.strapRead!.foot, 'Sleep HRV 62 ms · RHR 66');
    });

    test('low: a low band picks its own note', () async {
      when(() => service.fetchDay(_dayKey)).thenAnswer(
        (_) async => _day(
          readiness: 38,
          band: ReadinessBand.low,
          verdict: Verdict.rest,
          hrv: 31,
          restingHr: 62,
          respRate: 16.1,
          sleepMins: 359,
        ),
      );
      final controller = newController();

      await controller.load();

      expect(controller.state, RecoveryState.scored);
      expect(controller.heroValue, '38');
      expect(controller.verdictLabel, 'Rest');
      expect(controller.note, 'body is fighting');
    });

    test('estimate only: raw signals replace contributors', () async {
      when(() => service.fetchDay(_dayKey)).thenAnswer(
        (_) async => _day(
          readiness: null,
          band: null,
          verdict: null,
          readinessStatus: ReadinessStatus.calibrating,
          baselineNights: 6,
          baseline: null,
          hrv: 48,
          restingHr: 56,
          respRate: 14.8,
          sleepMins: 432,
        ),
      );
      final controller = newController();

      await controller.load();

      expect(controller.state, RecoveryState.calibrating);
      expect(controller.strapState, StrapReadState.estimateOnly);
      expect(controller.heroValue, 'Learning');
      expect(controller.verdictLabel, isNull);
      expect(controller.note, 'learning you');
      expect(controller.learningDaysText, '6 of 14');
      expect(controller.contributors, isEmpty);
      expect(controller.rawSignals.map((row) => row.label), [
        'HRV',
        'Resting HR',
        'Breath',
        'Sleep',
      ]);
      expect(controller.rawSignals.map((row) => row.value), [
        '48 ms',
        '56 bpm',
        '14.8',
        '7h 12m',
      ]);
      expect(controller.baselineAverageText, isNull);
      expect(controller.baselineNightsText, isNull);
      expect(controller.strapRead!.score, 91);
    });

    test('none today: a scored day without a strap estimate', () async {
      when(
        () => service.fetchDay(_dayKey),
      ).thenAnswer((_) async => _day(strap: null));
      final controller = newController();

      await controller.load();

      expect(controller.state, RecoveryState.scored);
      expect(controller.strapState, StrapReadState.noneToday);
      expect(controller.strapRead, isNull);
      expect(controller.heroValue, '78');
    });

    test('no baseline: raw signals and no baseline numbers', () async {
      when(() => service.fetchDay(_dayKey)).thenAnswer(
        (_) async => _day(
          readiness: null,
          band: null,
          verdict: null,
          readinessStatus: ReadinessStatus.noBaseline,
          baseline: null,
          hrv: 44,
          restingHr: 58,
          respRate: 15,
          sleepMins: 424,
        ),
      );
      final controller = newController();

      await controller.load();

      expect(controller.state, RecoveryState.noBaseline);
      expect(controller.heroValue, 'No baseline');
      expect(controller.note, 'no baseline to compare');
      expect(controller.baselineAverageText, isNull);
      expect(controller.rawSignals.last.value, '7h 04m');
    });

    test(
      'no HRV: the night has no HRV and the sleep score stands in',
      () async {
        when(() => service.fetchDay(_dayKey)).thenAnswer(
          (_) async => _day(
            readiness: null,
            band: null,
            verdict: null,
            readinessStatus: ReadinessStatus.noData,
            baseline: const RecoveryBaseline(average: 71, nightsScored: 30),
            hrv: null,
            restingHr: 54,
            respRate: 14.2,
            sleepMins: null,
            sleepScore: 86,
            strap: null,
          ),
        );
        final controller = newController();

        await controller.load();

        expect(controller.state, RecoveryState.noHrv);
        expect(controller.heroValue, 'No HRV');
        expect(controller.note, 'check the strap fit');
        expect(controller.rawSignals.first.value, '—');
        expect(controller.rawSignals.last.value, '86');
        expect(controller.baselineNightsText, '30 nights');
        expect(controller.baselineCenterText, 'Baseline 71');
        expect(controller.todayText, 'Today —');
      },
    );

    test('nothing stored: no day row at all', () async {
      when(() => service.fetchDay(_dayKey)).thenAnswer((_) async => null);
      final controller = newController();

      await controller.load();

      expect(controller.state, RecoveryState.nothingStored);
      expect(controller.heroValue, 'Nothing stored');
      expect(controller.note, 'No metrics for this day.');
      expect(controller.contributors, isEmpty);
      expect(controller.strapState, StrapReadState.noneToday);
    });

    test('loading: the first request is in flight', () async {
      final pending = Completer<DayMetric?>();
      when(() => service.fetchDay(_dayKey)).thenAnswer((_) => pending.future);
      final controller = newController();

      final load = controller.load();

      expect(controller.status.value, LoadStatus.loading);
      expect(controller.state, RecoveryState.loading);
      expect(controller.strapState, StrapReadState.loading);
      expect(controller.heroValue, isNull);
      expect(controller.note, isNull);

      pending.complete(_day());
      await load;

      expect(controller.state, RecoveryState.scored);
    });

    test('a refresh keeps the estimate on screen', () async {
      when(() => service.fetchDay(_dayKey)).thenAnswer((_) async => _day());
      final controller = newController();
      await controller.load();

      final pending = Completer<DayMetric?>();
      when(() => service.fetchDay(_dayKey)).thenAnswer((_) => pending.future);
      final load = controller.load();

      expect(controller.status.value, LoadStatus.loading);
      expect(controller.state, RecoveryState.scored);
      expect(controller.strapState, StrapReadState.both);
      expect(controller.strapRead!.score, 91);

      pending.complete(_day());
      await load;
    });

    test('a service failure gives the error state', () async {
      when(() => service.fetchDay(_dayKey)).thenThrow(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/daily-metrics',
        ),
      );
      final controller = newController();

      await controller.load();

      expect(controller.status.value, LoadStatus.failed);
      expect(controller.state, RecoveryState.error);
      expect(controller.heroValue, '—');
      expect(controller.note, 'check your connection');
      expect(controller.contributors, isEmpty);
    });

    test('missing API settings give the error state', () async {
      when(() => service.fetchDay(_dayKey)).thenThrow(const ApiNotConfigured());
      final controller = newController();

      await controller.load();

      expect(controller.status.value, LoadStatus.notConfigured);
      expect(controller.state, RecoveryState.error);
    });
  });

  test('a missing contributor input keeps its row in place', () async {
    when(() => service.fetchDay(_dayKey)).thenAnswer(
      (_) async => _day(
        contributors: const [
          ReadinessContributor(name: 'hrv', value: 52, delta: 6),
          ReadinessContributor(name: 'sleeping_hr', value: 54),
        ],
      ),
    );
    final controller = newController();

    await controller.load();

    expect(controller.contributors.map((row) => row.label), [
      'HRV',
      'Resting HR',
      'Breath',
      'Sleep',
    ]);
    expect(controller.contributors[1].value, '54 bpm');
    expect(controller.contributors[1].delta, isNull);
    expect(controller.contributors[2].value, isNull);
    expect(controller.contributors[3].value, isNull);
  });

  group('demo data', () {
    test('the bundled demo day parses through the real service', () async {
      final demo = DailyMetricsService(ApiConfigStorage(_MemoryStore()))
        ..demo = true;
      final controller = RecoveryController(demo);

      await controller.load();

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.state, RecoveryState.scored);
      expect(controller.strapState, StrapReadState.both);
      expect(controller.strapRead!.score, greaterThan(0));
      expect(controller.contributors, hasLength(4));
      expect(controller.note, isNotEmpty);
    });
  });
}

class _MemoryStore implements AuthKeyStore {
  final Map<String, String> values = {};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}
