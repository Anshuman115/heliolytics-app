// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/strap_parts_card.dart';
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
  score: 78,
  sleepHrvMs: 62,
  sleepRhrBpm: 66,
  components: StrapReadinessComponents(
    hrv: 89,
    skinTemp: 100,
    restingHr: 86,
    breathing: 100,
  ),
);

DayMetric _day({
  int? readiness = 78,
  ReadinessBand? band = ReadinessBand.good,
  Verdict? verdict = Verdict.push,
  ReadinessStatus? readinessStatus = ReadinessStatus.scored,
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
          baselineNights: 26,
        ),
  recoveryBaseline: baseline,
  strapReadiness: strap,
  hrvRmssd: hrv,
  restingHr: restingHr,
  respRate: respRate,
  sleepMins: sleepMins,
  sleepScore: sleepScore,
);

const StrapReadiness _oneHeldBack = StrapReadiness(
  dayKey: _dayKey,
  score: 58,
  components: StrapReadinessComponents(
    hrv: 41,
    skinTemp: 100,
    restingHr: 86,
    breathing: 100,
  ),
  holdingBack: ['hrv', 'somethingNew'],
);

DayMetric _nothing() => _day(
  readiness: null,
  band: null,
  verdict: null,
  readinessStatus: null,
  baseline: null,
  strap: null,
);

/// A night the strap has no score for.
DayMetric _noScore({RecoveryBaseline? baseline = _baseline}) => _day(
  readiness: null,
  band: null,
  verdict: null,
  readinessStatus: ReadinessStatus.noData,
  baseline: baseline,
  strap: null,
  hrv: 48,
  restingHr: 56,
  respRate: 14.8,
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
    TdMode mode = TdMode.light,
    Size size = const Size(600, 2600),
    double textScale = 1,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    final controller = Get.find<RecoveryController>();
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: themed(mode, TdDayState.on, const RecoveryView()),
        ),
      ),
    );
    await tester.pump();
    return controller;
  }

  RecoveryController put(DayMetric? Function() day, {String today = _dayKey}) {
    when(() => service.fetchDay(any())).thenAnswer((_) async => day());
    final controller = RecoveryController(
      service,
      notes: notes,
      sync: sync,
      dayKey: _dayKey,
      now: () => dayKeyToDate(today),
    );
    Get.put<RecoveryController>(controller);
    return controller;
  }

  testWidgets('scored: the score, the strap parts and the baseline', (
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
    expect(find.text('HRV'), findsOneWidget);
    expect(find.text('Skin temp'), findsOneWidget);
    expect(find.text('Resting HR'), findsOneWidget);
    expect(find.text('Breathing'), findsOneWidget);
    expect(find.text('89/100'), findsOneWidget);
    expect(
      find.text('Strap measured · HRV 62 ms · RHR 66 bpm'),
      findsOneWidget,
    );
    expect(find.text('Usual 71'), findsOneWidget);
    expect(find.text('Today 78'), findsOneWidget);
    expect(find.text('26 nights scored'), findsOneWidget);
    expect(find.text('Held the score back'), findsNothing);
  });

  const usualMark = ValueKey('baseline-usual');
  const scoreMark = ValueKey('baseline-score');

  testWidgets('the score and its verdict are read as one item', (tester) async {
    final semantics = tester.ensureSemantics();
    final controller = put(_day);
    await controller.load();
    await show(tester);

    final verdict = controller.day.value!.verdict!.label;
    expect(find.bySemanticsLabel('78\n$verdict'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('an older day names its date, not Today', (tester) async {
    final controller = put(_day, today: '2026-12-26');
    await controller.load();
    await show(tester);

    expect(find.text('Mon 30 Nov · 78'), findsOneWidget);
    expect(find.textContaining('Today'), findsNothing);
  });

  testWidgets('an unknown night count is left out, not shown as 0', (
    tester,
  ) async {
    final controller = put(() => _day(baseline: null));
    await controller.load();
    await show(tester);

    expect(find.textContaining('nights'), findsNothing);
    expect(find.text('No baseline yet'), findsOneWidget);
    expect(find.text('Today 78'), findsOneWidget);
    expect(find.byKey(const ValueKey('baseline-usual')), findsNothing);
  });

  for (final score in [0, 71, 100]) {
    testWidgets('a score of $score stays inside the comparison track', (
      tester,
    ) async {
      final controller = put(() => _day(readiness: score));
      await controller.load();
      await show(tester);

      final card = tester.getRect(
        find.ancestor(
          of: find.text('30-DAY BASELINE'),
          matching: find.byType(TdCard),
        ),
      );
      final mark = tester.getRect(find.byKey(scoreMark));
      final usual = tester.getRect(find.byKey(usualMark));
      expect(mark.left, greaterThanOrEqualTo(card.left + 20));
      expect(mark.right, lessThanOrEqualTo(card.right - 20));
      expect(find.text('Today $score'), findsOneWidget);
      expect(find.text('Usual 71'), findsOneWidget);
      if (score == 71) {
        expect(mark.center.dx, moreOrLessEquals(usual.center.dx));
      }
    });
  }

  testWidgets('a changed score of the same day fades, then settles', (
    tester,
  ) async {
    final controller = put(_day);
    await controller.load();
    await show(tester);
    expect(tester.hasRunningAnimations, isFalse);

    controller.day.value = _day(readiness: 80);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    expect(find.text('78'), findsOneWidget);
    expect(find.text('80'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(find.text('78'), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('one part holding back draws its chip only', (tester) async {
    final controller = put(
      () => _day(
        readiness: 58,
        band: ReadinessBand.low,
        verdict: Verdict.rest,
        strap: _oneHeldBack,
      ),
    );
    await controller.load();
    await show(tester);

    expect(find.text('Rest'), findsOneWidget);
    expect(find.text('Held the score back'), findsOneWidget);
    expect(find.text('HRV score low'), findsOneWidget);
    expect(find.text('Resting HR score low'), findsNothing);
    expect(find.text('somethingNew'), findsNothing);
  });

  testWidgets('no score: says so, keeps the readings and a resync', (
    tester,
  ) async {
    final controller = put(_noScore);
    await controller.load();
    await show(tester);

    expect(find.text('No score'), findsOneWidget);
    expect(
      find.text('Your strap has no score for this night.'),
      findsOneWidget,
    );
    expect(find.text('RAW SIGNALS'), findsOneWidget);
    expect(find.text('48 ms'), findsOneWidget);
    expect(find.text('56 bpm'), findsOneWidget);
    expect(find.text('7h 12m'), findsOneWidget);
    expect(find.text('Usual 71'), findsOneWidget);
    expect(find.byKey(usualMark), findsOneWidget);
    expect(find.byKey(scoreMark), findsNothing);
    expect(find.text('Sync again'), findsOneWidget);
    expect(find.byType(StrapPartsCard), findsNothing);
    expect(find.text('Push'), findsNothing);
  });

  testWidgets('no score and no baseline draws no baseline card', (
    tester,
  ) async {
    final controller = put(
      () => _noScore(
        baseline: const RecoveryBaseline(average: null, nightsScored: 0),
      ),
    );
    await controller.load();
    await show(tester);

    expect(find.text('30-DAY BASELINE'), findsNothing);
  });

  for (final mode in TdMode.values) {
    for (final (name, day) in [
      ('scored', () => _day(strap: _oneHeldBack, readiness: 58)),
      ('no score', _noScore),
    ]) {
      testWidgets('${mode.name}: $name fits 360 dp at 2x text', (
        tester,
      ) async {
        final controller = put(day);
        await controller.load();
        await show(
          tester,
          mode: mode,
          size: const Size(360, 3200),
          textScale: 2,
        );

        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('a score without readings still shows', (tester) async {
    final controller = put(() => _day(readinessStatus: null));
    await controller.load();
    await show(tester);

    expect(find.text('78'), findsOneWidget);
    expect(find.text('Nothing stored'), findsNothing);
  });

  testWidgets('nothing stored: the empty card takes over the page', (
    tester,
  ) async {
    final controller = put(_nothing);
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

  testWidgets('Sync now syncs the strap and says why it failed', (
    tester,
  ) async {
    when(
      () => sync.manualSync(),
    ).thenAnswer((_) async => const SyncFailed('Strap not found'));
    final controller = put(_nothing);
    await controller.load();
    await show(tester);

    await tester.tap(find.text('Sync now'));
    await tester.pumpAndSettle();

    verify(() => sync.manualSync()).called(1);
    expect(find.text('Strap not found'), findsOneWidget);
  });
}
