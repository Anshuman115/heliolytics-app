import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/recovery_baseline.dart';
import 'package:heliolytics/data/models/strap_readiness.dart';
import 'package:heliolytics/data/models/verdict.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/modules/recovery/controllers/recovery_controller.dart';

import '../recovery_test_support.dart';
import '../../../support/sync_runs_mock.dart';
import '../../../support/test_server.dart';

class _MockDailyMetricsService extends Mock implements DailyMetricsService {}

class _MockNotesService extends Mock implements NotesService {}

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
  late _MockNotesService notes;

  setUp(() {
    service = _MockDailyMetricsService();
    notes = _MockNotesService();
    when(
      () => notes.fetchDay(any()),
    ).thenAnswer((_) async => recoveryNotes(recoveryHighNote));
  });

  RecoveryController newController() =>
      RecoveryController(
        service,
        notes: notes,
        sync: SyncRunsMock(),
        dayKey: _dayKey,
      );

  group('OpenPencil states', () {
    test('both: our score and the strap estimate are shown apart', () async {
      when(() => service.fetchDay(_dayKey)).thenAnswer((_) async => _day());
      final controller = newController();

      await controller.load();

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.state, RecoveryState.scored);
      expect(controller.strapState, StrapReadState.both);
      expect(controller.dayLabel, 'Mon 30 Nov');
      expect(controller.score, 78);
      expect(controller.day.value!.verdict, Verdict.push);
      expect(controller.contributors.map((row) => row.name), [
        'hrv',
        'sleeping_hr',
        'resp_rate',
        'sleep',
      ]);
      expect(controller.contributors.map((row) => row.value), [
        '52',
        '54',
        '14.2',
        '86',
      ]);
      expect(controller.contributors.map((row) => row.delta), [
        '+6',
        '−3',
        '+0.1',
        '+9',
      ]);
      expect(controller.baselineAverage, 71);
      expect(controller.baselineNightsScored, 26);
      expect(controller.learningNights, isNull);
      expect(controller.rawSignals, isEmpty);
      expect(controller.strapRead!.score, 91);
      expect(controller.strapRead!.scores.map((row) => row.name), [
        'hrv',
        'skin_temp',
        'resting_hr',
        'breathing',
      ]);
      expect(controller.strapRead!.scores.map((row) => row.value), [
        '89',
        '100',
        '86',
        '100',
      ]);
      expect(controller.strapRead!.sleepHrvMs, 62);
      expect(controller.strapRead!.sleepRhrBpm, 66);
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
      expect(controller.score, 38);
      expect(controller.day.value!.verdict, Verdict.rest);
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
      expect(controller.score, isNull);
      expect(controller.day.value!.verdict, isNull);
      expect(controller.learningNights, 6);
      expect(controller.contributors, isEmpty);
      expect(controller.rawSignals.map((row) => row.name), [
        'hrv',
        'sleeping_hr',
        'resp_rate',
        'sleep',
      ]);
      expect(controller.rawSignals.map((row) => row.value), [
        '48',
        '56',
        '14.8',
        '7h 12m',
      ]);
      expect(controller.baselineAverage, isNull);
      expect(controller.baselineNightsScored, isNull);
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
      expect(controller.score, 78);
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
      expect(controller.score, isNull);
      expect(controller.baselineAverage, isNull);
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
        expect(controller.score, isNull);
        expect(controller.rawSignals.first.value, '—');
        expect(controller.rawSignals.last.value, '86');
        expect(controller.baselineNightsScored, 30);
        expect(controller.baselineAverage, 71);
      },
    );

    test('nothing stored: no day row at all', () async {
      when(() => service.fetchDay(_dayKey)).thenAnswer((_) async => null);
      final controller = newController();

      await controller.load();

      expect(controller.state, RecoveryState.nothingStored);
      expect(controller.score, isNull);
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
      expect(controller.score, isNull);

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
      expect(controller.score, isNull);
      expect(controller.contributors, isEmpty);
    });
  });

  test(
    'every served contributor with a value is listed in fixed order',
    () async {
      when(() => service.fetchDay(_dayKey)).thenAnswer(
        (_) async => _day(
          contributors: const [
            ReadinessContributor(name: 'sleep', value: 86, delta: 9),
            ReadinessContributor(
              name: 'skin_temp',
              value: 34.1817,
              delta: 0.10375,
              effect: ContributorEffect.holdingBack,
            ),
            ReadinessContributor(name: 'resp_rate', value: 14.2, delta: 0.1),
            ReadinessContributor(
              name: 'hrv_balance',
              value: 4.108215,
              delta: 0.009697,
              effect: ContributorEffect.helping,
            ),
            ReadinessContributor(name: 'sleeping_hr', value: 54, delta: -3),
            ReadinessContributor(name: 'hrv', value: 52, delta: 6),
          ],
        ),
      );
      final controller = newController();

      await controller.load();

      final rows = controller.contributors;
      expect(rows.map((row) => row.name), [
        'hrv',
        'hrv_balance',
        'sleeping_hr',
        'resp_rate',
        'skin_temp',
        'sleep',
      ]);
      // HRV balance is ln(ms) on the wire and shows in ms.
      expect(rows[1].value, '60.8');
      expect(rows[1].delta, '+0.6');
      expect(rows[1].tone, ContributorTone.helps);
      // Skin temp is an absolute reading: no sign on the value.
      expect(rows[4].value, '34.2');
      expect(rows[4].delta, '+0.1');
      // The server's effect decides, not the direction of the delta.
      expect(rows[4].tone, ContributorTone.holdsBack);
    },
  );

  test(
    'HRV balance and skin temp are left out when the server sends no value',
    () async {
      when(() => service.fetchDay(_dayKey)).thenAnswer(
        (_) async => _day(
          contributors: const [
            ReadinessContributor(name: 'hrv', value: 52, delta: 6),
            ReadinessContributor(name: 'hrv_balance'),
            ReadinessContributor(
              name: 'skin_temp',
              effect: ContributorEffect.normal,
            ),
          ],
        ),
      );
      final controller = newController();

      await controller.load();

      expect(controller.contributors.map((row) => row.name), [
        'hrv',
        'sleeping_hr',
        'resp_rate',
        'sleep',
      ]);
    },
  );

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

    expect(controller.contributors.map((row) => row.name), [
      'hrv',
      'sleeping_hr',
      'resp_rate',
      'sleep',
    ]);
    expect(controller.contributors[1].value, '54');
    expect(controller.contributors[1].delta, isNull);
    expect(controller.contributors[2].value, isNull);
    expect(controller.contributors[3].value, isNull);
  });

  test('delta tone: direction per contributor and the even band', () async {
    when(() => service.fetchDay(_dayKey)).thenAnswer(
      (_) async => _day(
        contributors: const [
          ReadinessContributor(name: 'hrv', value: 46, delta: -6),
          ReadinessContributor(name: 'sleeping_hr', value: 55, delta: 1.4),
          ReadinessContributor(name: 'resp_rate', value: 14.2, delta: 0.1),
          ReadinessContributor(name: 'sleep', value: 89, delta: 3),
        ],
      ),
    );
    final controller = newController();

    await controller.load();

    expect(controller.contributors.map((row) => row.tone), [
      ContributorTone.holdsBack,
      ContributorTone.holdsBack,
      ContributorTone.even,
      ContributorTone.helps,
    ]);
  });

  test('held-back chips come in OpenPencil order whatever order is served', () async {
    when(() => service.fetchDay(_dayKey)).thenAnswer(
      (_) async => _day(
        contributors: const [
          ReadinessContributor(name: 'sleep', value: 58, delta: -18),
          ReadinessContributor(name: 'skin_temp', value: 0.4, delta: 0.6),
          ReadinessContributor(name: 'hrv', value: 31, delta: -21),
          ReadinessContributor(name: 'resp_rate', value: 16.1, delta: 1.4),
          ReadinessContributor(name: 'sleeping_hr', value: 62, delta: 8),
        ],
      ),
    );
    final controller = newController();

    await controller.load();

    expect(controller.heldBackContributors, [
      'hrv',
      'sleeping_hr',
      'resp_rate',
      'skin_temp',
      'sleep',
    ]);
  });

  test('chips leave out even changes, helping changes and balance', () async {
    when(() => service.fetchDay(_dayKey)).thenAnswer(
      (_) async => _day(
        contributors: const [
          ReadinessContributor(name: 'hrv', value: 52, delta: 6),
          ReadinessContributor(name: 'hrv_balance', value: 0.2, delta: -0.9),
          ReadinessContributor(name: 'sleeping_hr', value: 54, delta: -3),
          ReadinessContributor(name: 'resp_rate', value: 14.2, delta: 0.3),
          ReadinessContributor(name: 'skin_temp', value: 0.3, delta: -0.3),
          ReadinessContributor(name: 'sleep', value: 86, delta: 9),
        ],
      ),
    );
    final controller = newController();

    await controller.load();

    expect(controller.heldBackContributors, isEmpty);
  });

  test('chips stay empty while our score is withheld', () async {
    when(() => service.fetchDay(_dayKey)).thenAnswer(
      (_) async => _day(
        readiness: null,
        band: null,
        verdict: null,
        readinessStatus: ReadinessStatus.calibrating,
        baseline: null,
        contributors: const [
          ReadinessContributor(name: 'hrv', value: 31, delta: -21),
        ],
      ),
    );
    final controller = newController();

    await controller.load();

    expect(controller.state, RecoveryState.calibrating);
    expect(controller.heldBackContributors, isEmpty);
  });

  group('notes', () {
    test('the day lines arrive with the day, one getter per row', () async {
      when(() => service.fetchDay(_dayKey)).thenAnswer((_) async => _day());
      final controller = newController();

      await controller.load();

      expect(controller.dayNotes.value?.dayKey, _dayKey);
      expect(controller.noteRecovery, recoveryHighNote);
      expect(controller.noteStrapRead, recoveryHighNote);
    });

    test('a failed notes fetch leaves null and the day still loads', () async {
      when(() => service.fetchDay(_dayKey)).thenAnswer((_) async => _day());
      when(() => notes.fetchDay(any())).thenThrow(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/notes',
        ),
      );
      final controller = newController();

      await controller.load();

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.state, RecoveryState.scored);
      expect(controller.dayNotes.value, isNull);
      expect(controller.noteRecovery, isNull);
      expect(controller.noteStrapRead, isNull);
    });
  });

  group('demo data', () {
    test('the bundled demo day parses through the real service', () async {
      final demo = DailyMetricsService(testServer())
        ..demo = true;
      final controller = RecoveryController(demo, notes: notes, sync: SyncRunsMock());

      await controller.load();

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.state, RecoveryState.scored);
      expect(controller.strapState, StrapReadState.both);
      expect(controller.strapRead!.score, greaterThan(0));
      expect(controller.contributors.map((row) => row.name), [
        'hrv',
        'hrv_balance',
        'sleeping_hr',
        'resp_rate',
        'skin_temp',
        'sleep',
      ]);
    });
  });
}
