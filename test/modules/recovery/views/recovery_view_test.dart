// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/recovery_baseline.dart';
import 'package:heliolytics/data/models/strap_readiness.dart';
import 'package:heliolytics/data/models/verdict.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/modules/recovery/controllers/recovery_controller.dart';
import 'package:heliolytics/modules/recovery/views/recovery_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../../../support/sync_runs_mock.dart';
import '../recovery_test_support.dart';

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

/// A scored day with a low band, drawn as `Thu 3 Dec`.
DayMetric _lowDay() => _day(
  readiness: 38,
  band: ReadinessBand.low,
  verdict: Verdict.rest,
  contributors: const [
    ReadinessContributor(name: 'hrv', value: 31, delta: -21),
    ReadinessContributor(name: 'sleeping_hr', value: 62, delta: 8),
    ReadinessContributor(name: 'resp_rate', value: 16.1, delta: 1.4),
    ReadinessContributor(name: 'skin_temp', value: 0.4, delta: 0.6),
    ReadinessContributor(name: 'sleep', value: 58, delta: -18),
  ],
  hrv: 31,
  restingHr: 62,
  respRate: 16.1,
  sleepMins: 359,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _MockDailyMetricsService service;
  late _MockNotesService notes;
  late SyncRunsMock sync;

  setUp(() {
    service = _MockDailyMetricsService();
    notes = _MockNotesService();
    sync = SyncRunsMock();
    when(
      () => notes.fetchDay(any()),
    ).thenAnswer((_) async => recoveryNotes(recoveryHighNote));
  });

  tearDown(resetGetx);

  Future<RecoveryController> show(
    WidgetTester tester, {
    bool showStrap = true,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(600, 2600);
    addTearDown(tester.view.reset);
    final controller = Get.find<RecoveryController>();
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          RecoveryView(showStrap: showStrap),
        ),
      ),
    );
    await tester.pump();
    return controller;
  }

  RecoveryController put(DayMetric? Function() day) {
    when(() => service.fetchDay(any())).thenAnswer((_) async => day());
    final controller = RecoveryController(
      service,
      notes: notes,
      sync: sync,
      dayKey: _dayKey,
    );
    Get.put<RecoveryController>(controller);
    return controller;
  }

  testWidgets('scored: the score, its contributors and the strap reading', (
    tester,
  ) async {
    final controller = put(_day);
    await controller.load();
    await show(tester);

    expect(find.text('Recovery'), findsOneWidget);
    expect(find.text('RECOVERY'), findsOneWidget);
    expect(find.text('Mon 30 Nov'), findsOneWidget);
    expect(find.text('78'), findsOneWidget);
    expect(find.text('Push'), findsOneWidget);
    expect(find.text('sleep carried you'), findsOneWidget);
    expect(find.text('CONTRIBUTORS'), findsOneWidget);
    expect(find.text('HRV'), findsNWidgets(2));
    expect(find.text('Resting HR'), findsNWidgets(2));
    expect(find.text('Breath'), findsOneWidget);
    expect(find.text('Sleep'), findsOneWidget);
    expect(find.text('52 ms'), findsOneWidget);
    expect(find.text('54 bpm'), findsOneWidget);
    expect(find.text('14.2'), findsOneWidget);
    expect(find.text('86'), findsNWidgets(2));
    expect(find.text('+6'), findsOneWidget);
    expect(find.text('−3'), findsOneWidget);
    expect(find.text('+0.1'), findsOneWidget);
    expect(find.text('+9'), findsOneWidget);
    expect(find.text('Baseline 71'), findsOneWidget);
    expect(find.text('Today 78'), findsOneWidget);
    expect(find.text('26 nights scored.'), findsOneWidget);
    expect(find.text("STRAP'S READ"), findsOneWidget);
    expect(find.text("Strap's own score"), findsOneWidget);
    expect(find.text('Skin temp'), findsOneWidget);
    expect(find.text('Breathing'), findsOneWidget);
    expect(find.text('Sleep HRV 62 ms · RHR 66'), findsOneWidget);
  });

  testWidgets('scored: HRV balance and skin temp rows with the delta in °C', (
    tester,
  ) async {
    final controller = put(
      () => _day(
        contributors: const [
          ReadinessContributor(name: 'hrv', value: 52, delta: 6),
          ReadinessContributor(
            name: 'hrv_balance',
            value: 4.108215,
            delta: 0.009697,
            effect: ContributorEffect.normal,
          ),
          ReadinessContributor(name: 'sleeping_hr', value: 54, delta: -3),
          ReadinessContributor(name: 'resp_rate', value: 14.2, delta: 0.1),
          ReadinessContributor(
            name: 'skin_temp',
            value: 34.1817,
            delta: 0.10375,
            effect: ContributorEffect.normal,
          ),
          ReadinessContributor(name: 'sleep', value: 86, delta: 9),
        ],
      ),
    );
    await controller.load();
    await show(tester);

    expect(find.text('HRV balance'), findsOneWidget);
    expect(find.text('60.8 ms'), findsOneWidget);
    expect(find.text('+0.6'), findsOneWidget);
    // The strap card also has a Skin temp row.
    expect(find.text('Skin temp'), findsNWidgets(2));
    expect(find.text('34.2 °C'), findsOneWidget);
    expect(find.text('+0.1 °C'), findsOneWidget);
  });

  testWidgets('low: the fighting note and one chip per held-back contributor', (
    tester,
  ) async {
    when(
      () => notes.fetchDay(any()),
    ).thenAnswer((_) async => recoveryNotes(recoveryLowNote));
    final controller = put(_lowDay);
    await controller.load();
    await show(tester);

    expect(find.text('38'), findsOneWidget);
    expect(find.text('Rest'), findsOneWidget);
    expect(find.text('body is fighting'), findsOneWidget);
    expect(find.text('Baseline 71'), findsOneWidget);
    expect(find.text('Today 38'), findsOneWidget);
    expect(find.text('HRV low'), findsOneWidget);
    expect(find.text('RHR high'), findsOneWidget);
    expect(find.text('Breath high'), findsOneWidget);
    expect(find.text('Temp high'), findsOneWidget);
    expect(find.text('Sleep short'), findsOneWidget);
  });

  testWidgets('calibrating: the learning word and the night dots', (
    tester,
  ) async {
    final controller = put(
      () => _day(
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
    await controller.load();
    await show(tester);

    expect(find.text('Learning'), findsOneWidget);
    expect(find.text('learning you'), findsOneWidget);
    expect(find.text('BASELINE'), findsOneWidget);
    expect(find.text('6 of 14'), findsOneWidget);
    expect(find.text('RAW SIGNALS'), findsOneWidget);
    expect(find.text('CONTRIBUTORS'), findsNothing);
    expect(find.text('48 ms'), findsOneWidget);
    expect(find.text('56 bpm'), findsOneWidget);
    expect(find.text('7h 12m'), findsOneWidget);
    expect(find.text('Not enough nights yet.'), findsOneWidget);
    expect(find.text('Calibrating · 6 of 14 nights.'), findsOneWidget);
    expect(find.text('STRAP ESTIMATE'), findsOneWidget);
  });

  testWidgets('no baseline: the word, the raw signals and the reason', (
    tester,
  ) async {
    final controller = put(
      () => _day(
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
    await controller.load();
    await show(tester);

    expect(find.text('No baseline'), findsOneWidget);
    expect(find.text('no baseline to compare'), findsOneWidget);
    expect(find.text('No HRV nights yet.'), findsOneWidget);
    expect(find.text('No usable HRV baseline yet.'), findsOneWidget);
    expect(find.text('7h 04m'), findsOneWidget);
  });

  testWidgets('no HRV: the em dash, the standing baseline and a resync', (
    tester,
  ) async {
    final controller = put(
      () => _day(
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
    await controller.load();
    await show(tester);

    expect(find.text('No HRV'), findsOneWidget);
    expect(find.text('check the strap fit'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('30 nights'), findsOneWidget);
    expect(find.text('Today —'), findsOneWidget);
    expect(find.text('No overnight HRV this night.'), findsOneWidget);
    expect(find.text('Sync again'), findsOneWidget);
  });

  testWidgets('nothing stored: the empty card takes over the page', (
    tester,
  ) async {
    final controller = put(
      () => _day(readinessStatus: null, baseline: null, strap: null),
    );
    await controller.load();
    await show(tester);

    expect(find.text('Nothing stored'), findsOneWidget);
    expect(find.text('No metrics for this day.'), findsOneWidget);
    expect(find.text('Sync now'), findsOneWidget);
    expect(find.text('nothing to score'), findsOneWidget);
    expect(find.text('RECOVERY'), findsOneWidget);
  });

  testWidgets('error: the problem banner, the dash hero and a retry', (
    tester,
  ) async {
    put(
      () => throw const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/daily-metrics',
      ),
    );
    final controller = Get.find<RecoveryController>();
    await controller.load();
    await show(tester);

    expect(find.text('Recovery unavailable'), findsOneWidget);
    expect(find.text("Couldn't load this day"), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Nothing to show.'), findsOneWidget);
    expect(find.text('check your connection'), findsOneWidget);
  });

  testWidgets('loading: only the title bar and the skeletons', (tester) async {
    final pending = Completer<DayMetric?>();
    when(() => service.fetchDay(any())).thenAnswer((_) => pending.future);
    Get.put<RecoveryController>(
      RecoveryController(
        service,
        notes: notes,
        sync: SyncRunsMock(),
        dayKey: _dayKey,
      ),
    );
    await show(tester);

    expect(find.text('Recovery'), findsOneWidget);
    expect(find.text('RECOVERY'), findsNothing);
    expect(find.textContaining('nights'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byIcon(TdIcons.chevronLeft), findsOneWidget);

    pending.complete(_day());
    await tester.pumpAndSettle();

    expect(find.text('RECOVERY'), findsOneWidget);
  });

  testWidgets('none today: a scored page without a strap reading', (
    tester,
  ) async {
    final controller = put(() => _day(strap: null));
    await controller.load();
    await show(tester);

    expect(find.text("Strap's read"), findsOneWidget);
    expect(find.text('Not yet'), findsOneWidget);
    expect(find.text("STRAP'S READ"), findsNothing);
  });

  testWidgets('the strap block is left off when the page asks for it', (
    tester,
  ) async {
    final controller = put(_day);
    await controller.load();
    await show(tester, showStrap: false);

    expect(find.text("Strap's read"), findsNothing);
    expect(find.text("STRAP'S READ"), findsNothing);
  });

  testWidgets('Sync now syncs the strap and says why it failed', (
    tester,
  ) async {
    when(
      () => sync.manualSync(),
    ).thenAnswer((_) async => const SyncFailed('Strap not found'));
    final controller = put(
      () => _day(readinessStatus: null, baseline: null, strap: null),
    );
    await controller.load();
    await show(tester);

    await tester.tap(find.text('Sync now'));
    await tester.pumpAndSettle();

    verify(() => sync.manualSync()).called(1);
    expect(find.text('Strap not found'), findsOneWidget);
  });
}
