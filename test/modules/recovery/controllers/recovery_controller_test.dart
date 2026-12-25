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

DayMetric _day({
  int? readiness = 78,
  ReadinessBand? band = ReadinessBand.good,
  Verdict? verdict = Verdict.push,
  ReadinessStatus? readinessStatus = ReadinessStatus.scored,
  List<String> holdingBack = const [],
  RecoveryBaseline? baseline = _baseline,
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
          baselineNights: 26,
        ),
  recoveryBaseline: baseline,
  strapReadiness: readiness == null
      ? null
      : StrapReadiness(
          dayKey: _dayKey,
          score: readiness,
          holdingBack: holdingBack,
        ),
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
    test('scored: the strap score and baseline', () async {
      when(() => service.fetchDay(_dayKey)).thenAnswer((_) async => _day());
      final controller = newController();

      await controller.load();

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.state, RecoveryState.scored);
      expect(controller.dayLabel, 'Mon 30 Nov');
      expect(controller.score, 78);
      expect(controller.day.value!.verdict, Verdict.push);
      expect(controller.baselineAverage, 71);
      expect(controller.baselineNightsScored, 26);
      expect(controller.rawSignals, isEmpty);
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

    test('no score: raw signals and the baseline stand', () async {
      when(() => service.fetchDay(_dayKey)).thenAnswer(
        (_) async => _day(
          readiness: null,
          band: null,
          verdict: null,
          readinessStatus: ReadinessStatus.noData,
          baseline: const RecoveryBaseline(average: 71, nightsScored: 30),
          hrv: null,
          sleepMins: null,
        ),
      );
      final controller = newController();

      await controller.load();

      expect(controller.state, RecoveryState.noScore);
      expect(controller.score, isNull);
      expect(controller.rawSignals.map((row) => row.value), [
        '—',
        '54',
        '14.2',
        '86',
      ]);
      expect(controller.baselineNightsScored, 30);
      expect(controller.baselineAverage, 71);
    });

    test('nothing stored: no day row at all', () async {
      when(() => service.fetchDay(_dayKey)).thenAnswer((_) async => null);
      final controller = newController();

      await controller.load();

      expect(controller.state, RecoveryState.nothingStored);
      expect(controller.score, isNull);
    });

    test('loading: the first request is in flight', () async {
      final pending = Completer<DayMetric?>();
      when(() => service.fetchDay(_dayKey)).thenAnswer((_) => pending.future);
      final controller = newController();

      final load = controller.load();

      expect(controller.status.value, LoadStatus.loading);
      expect(controller.state, RecoveryState.loading);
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
      expect(controller.score, 78);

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
    });
  });

  group('notes', () {
    test('the day line arrives with the day', () async {
      when(() => service.fetchDay(_dayKey)).thenAnswer((_) async => _day());
      final controller = newController();

      await controller.load();

      expect(controller.dayNotes.value?.dayKey, _dayKey);
      expect(controller.note, recoveryHighNote);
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
      expect(controller.note, isNull);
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
      expect(controller.score, controller.day.value!.strapReadiness!.score);
    });
  });
}
