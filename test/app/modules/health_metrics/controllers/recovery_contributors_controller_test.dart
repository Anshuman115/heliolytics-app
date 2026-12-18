import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/your_normal.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/recovery_contributors_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<RecoveryContributorsController> _load(
  RecoveryContributorsFixture fixture,
) async {
  final controller = fixture.put();
  await controller.load();
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(resetGetx);

  test('nine readings draw the list and the count', () async {
    final controller = await _load(RecoveryContributorsFixture.nine());

    expect(controller.pageState, RecoveryContributorsPageState.nine);
    expect(controller.status.value, LoadStatus.ready);
    expect(controller.readiness, 78);
    expect(controller.verdict?.label, 'Push');
    expect(controller.servedCount, 9);
    expect(controller.of, 9);
    expect(controller.rows, hasLength(9));
    expect(
      controller.rows.map((row) => row.name),
      RecoveryContributorsController.contributorOrder,
    );
    expect(controller.rows.first.value, 52);
    expect(controller.rows.first.effect, ContributorEffect.helping);
    expect(controller.rows.last.effect, ContributorEffect.helping);
    expect(controller.note, "yesterday's Load weighed in");
    expect(controller.dayLabel, 'Mon 30 Nov');
    expect(controller.savedCopyClock, isNull);
  });

  test('the sleep rows print the asleep duration, not the score', () async {
    final controller = await _load(RecoveryContributorsFixture.nine());
    final byName = {for (final row in controller.rows) row.name: row};

    expect(byName['sleep']!.value, 466);
    expect(byName['hrv_balance']!.value, 432);
    expect(controller.lastNightSleepMins, 466);
    expect(controller.recentSleepMins, 432);
    expect(byName['hrv_balance']!.nights, 7);
  });

  test(
    'six readings draw the some-missing state and the learning row',
    () async {
      final controller = await _load(RecoveryContributorsFixture.someMissing());
      final byName = {for (final row in controller.rows) row.name: row};

      expect(controller.pageState, RecoveryContributorsPageState.someMissing);
      expect(controller.servedCount, 6);
      expect(controller.of, 9);
      expect(controller.rows, hasLength(9));
      expect(byName['skin_temp']!.hasReading, isFalse);
      expect(byName['skin_temp']!.isLearning, isFalse);
      expect(byName['load']!.hasReading, isFalse);
      expect(byName['load']!.n, 3);
      expect(byName['load']!.isLearning, isTrue);
      expect(byName['blood_oxygen']!.hasReading, isFalse);
      expect(controller.note, "scored from what's there");
    },
  );

  test('a row without a served effect draws no state', () async {
    final controller = await _load(RecoveryContributorsFixture.withoutEffect());
    final hrv = controller.rows.first;

    expect(controller.pageState, RecoveryContributorsPageState.nine);
    expect(hrv.effect, isNull);
    expect(hrv.hasReading, isTrue);
  });

  test('a contributor the server does not send is hidden', () async {
    final controller = await _load(RecoveryContributorsFixture.nine());
    controller.day.value = DayMetric(
      dayKey: healthDayKey,
      sleepMins: 466,
      skinTempDeviationC: 0.1,
      readiness: 78,
      readinessComponents: ReadinessComponents(
        status: ReadinessStatus.scored,
        baselineNights: 30,
        flags: const [],
        contributors: openPencilContributors().take(7).toList(),
      ),
    );

    expect(controller.rows, hasLength(7));
    expect(controller.rows.last.name, 'load');
    expect(controller.servedCount, 7);
    expect(controller.of, 9);
    expect(controller.pageState, RecoveryContributorsPageState.nine);
  });

  test('the detail opens on one row, bands the value and closes', () async {
    final controller = await _load(RecoveryContributorsFixture.nine());

    controller.openDetail('hrv');

    expect(controller.pageState, RecoveryContributorsPageState.oneDetail);
    expect(controller.detailName.value, 'hrv');
    expect(controller.detailRow?.value, 52);
    expect(controller.detailLow, 44);
    expect(controller.detailHigh, 68);
    expect(controller.detailZone, NormalZone.normal);
    expect(controller.detailRow?.series7, hasLength(7));

    controller.closeDetail();

    expect(controller.pageState, RecoveryContributorsPageState.nine);
    expect(controller.detailRow, isNull);
    expect(controller.detailZone, isNull);
  });

  test('a detail above the usual band reads above', () async {
    final controller = await _load(RecoveryContributorsFixture.nine());
    controller.day.value = const DayMetric(
      dayKey: healthDayKey,
      sleepMins: 466,
      readiness: 78,
      readinessComponents: ReadinessComponents(
        status: ReadinessStatus.scored,
        baselineNights: 30,
        flags: [],
        contributors: [
          ReadinessContributor(
            name: 'hrv',
            value: 70,
            center: 52,
            sd: 6,
            effect: ContributorEffect.helping,
          ),
        ],
      ),
    );

    controller.openDetail('hrv');

    expect(controller.detailZone, NormalZone.high);
  });

  test('a contributor with no usual signal draws no band', () async {
    final controller = await _load(RecoveryContributorsFixture.nine());

    controller.openDetail('load');

    expect(controller.detailRow?.value, 17.2);
    expect(controller.detailSignal, isNull);
    expect(controller.detailLow, isNull);
    expect(controller.detailZone, isNull);
  });

  test('a failed usual-band read keeps the page and hides the band', () async {
    final controller = await _load(RecoveryContributorsFixture.normalFail());

    expect(controller.status.value, LoadStatus.ready);
    expect(controller.pageState, RecoveryContributorsPageState.nine);

    controller.openDetail('hrv');

    expect(controller.pageState, RecoveryContributorsPageState.oneDetail);
    expect(controller.detailRow?.value, 52);
    expect(controller.detailSignal, isNull);
    expect(controller.detailZone, isNull);
  });

  test('skin temp reads the day deviation against its usual band', () async {
    final controller = await _load(
      RecoveryContributorsFixture.skinTemp(const [
        0.1,
        null,
        -0.42,
        0.0,
        null,
        0.1,
        0.25,
      ]),
    );

    controller.openDetail('skin_temp');

    expect(controller.detailRow?.value, 0.25);
    expect(controller.detailIsDeviation, isTrue);
    expect(controller.detailLow, -0.3);
    expect(controller.detailHigh, 0.4);
    expect(controller.detailZone, NormalZone.normal);
    expect(controller.detailRow?.series7, [
      0.1,
      null,
      -0.42,
      0.0,
      null,
      0.1,
      0.25,
    ]);
  });

  test('a negative skin temp deviation keeps its sign and reads low', () async {
    final controller = await _load(
      RecoveryContributorsFixture.skinTemp(const [
        0.1,
        0.2,
        -0.1,
        0.1,
        0.3,
        0.0,
        -0.42,
      ]),
    );

    controller.openDetail('skin_temp');

    expect(controller.detailRow?.value, -0.42);
    expect(controller.detailZone, NormalZone.low);
  });

  test('a day without a skin temp deviation has no reading', () async {
    final controller = await _load(
      RecoveryContributorsFixture.skinTemp(const [
        0.1,
        0.2,
        -0.1,
        0.1,
        0.3,
        0.0,
        null,
      ]),
    );
    final skin = controller.rows.firstWhere((row) => row.name == 'skin_temp');

    expect(skin.value, isNull);
    expect(skin.hasReading, isFalse);
    expect(skin.series7.last, isNull);
    expect(controller.pageState, RecoveryContributorsPageState.someMissing);

    controller.openDetail('skin_temp');

    expect(controller.detailName.value, isNull);
  });

  test('a row with no reading cannot open its detail', () async {
    final controller = await _load(RecoveryContributorsFixture.someMissing());

    controller.openDetail('skin_temp');

    expect(controller.detailName.value, isNull);
    expect(controller.pageState, RecoveryContributorsPageState.someMissing);
  });

  test('a failed request draws the notice', () async {
    final controller = await _load(RecoveryContributorsFixture.failed());

    expect(controller.pageState, RecoveryContributorsPageState.failed);
    expect(controller.status.value, LoadStatus.failed);
  });

  test('a pending request keeps the loading state', () async {
    final controller = RecoveryContributorsFixture.loading().put();
    await Future<void>.delayed(Duration.zero);

    expect(controller.pageState, RecoveryContributorsPageState.loading);
  });

  test('a saved copy draws the offline state with its time', () async {
    final controller = await _load(RecoveryContributorsFixture.offline());

    expect(controller.pageState, RecoveryContributorsPageState.offline);
    expect(controller.savedCopyClock, '09:02');
    expect(controller.servedCount, 9);
  });

  test('a failed note read leaves the note empty', () async {
    final controller = await _load(RecoveryContributorsFixture.notesFail());

    expect(controller.pageState, RecoveryContributorsPageState.nine);
    expect(controller.note, isNull);
  });

  test('moving the day reads it again', () async {
    final controller = await _load(RecoveryContributorsFixture.nine());

    await controller.setDay('2026-11-29');

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.day.value?.dayKey, '2026-11-29');
    expect(controller.dayLabel, 'Sun 29 Nov');
  });

  test('next day with a failed note read keeps no old note', () async {
    final fixture = RecoveryContributorsFixture.nine();
    when(
      () => fixture.metrics.fetchRange(from: '2026-11-24', to: '2026-11-30'),
    ).thenAnswer((_) async => recoveryDays());
    when(
      () => fixture.metrics.fetchRange(from: '2026-11-23', to: '2026-11-29'),
    ).thenAnswer(
      (_) async => [
        const DayMetric(dayKey: '2026-11-29', sleepMins: 430, readiness: 70),
      ],
    );
    when(() => fixture.notes.fetchDay('2026-11-30')).thenAnswer(
      (_) async => healthNotes(
        "yesterday's Load weighed in",
        slot: RecoveryContributorsController.noteSlot,
      ),
    );
    when(() => fixture.notes.fetchDay('2026-11-29')).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/notes',
      ),
    );
    when(
      () => fixture.normal.fetchDay(any()),
    ).thenAnswer((_) async => healthYourNormal());
    final controller = RecoveryContributorsController(
      dayKey: healthDayKey,
      metrics: fixture.metrics,
      normal: fixture.normal,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );

    await controller.load();
    expect(controller.note, "yesterday's Load weighed in");

    await controller.setDay('2026-11-29');

    expect(controller.status.value, LoadStatus.ready);
    expect(controller.readiness, 70);
    expect(controller.note, isNull);
  });

  test('a late note for an old day never replaces the new day note', () async {
    final fixture = RecoveryContributorsFixture.nine();
    final oldNotes = Completer<DayNotes>();
    when(
      () => fixture.notes.fetchDay('2026-11-30'),
    ).thenAnswer((_) => oldNotes.future);
    when(() => fixture.notes.fetchDay('2026-11-29')).thenAnswer(
      (_) async => healthNotes(
        'fresh note',
        slot: RecoveryContributorsController.noteSlot,
      ),
    );
    when(
      () => fixture.metrics.fetchRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((_) async => recoveryDays());
    when(
      () => fixture.normal.fetchDay(any()),
    ).thenAnswer((_) async => healthYourNormal());
    final controller = RecoveryContributorsController(
      dayKey: healthDayKey,
      metrics: fixture.metrics,
      normal: fixture.normal,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );

    final staleLoad = controller.load();
    await controller.setDay('2026-11-29');
    oldNotes.complete(
      healthNotes('old note', slot: RecoveryContributorsController.noteSlot),
    );
    await staleLoad;

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.note, 'fresh note');
  });

  test('a late reply for an old day never replaces the new day', () async {
    final fixture = RecoveryContributorsFixture.nine();
    final old = Completer<List<DayMetric>>();
    final fresh = Completer<List<DayMetric>>();
    when(
      () => fixture.metrics.fetchRange(from: '2026-11-24', to: '2026-11-30'),
    ).thenAnswer((_) => old.future);
    when(
      () => fixture.metrics.fetchRange(from: '2026-11-23', to: '2026-11-29'),
    ).thenAnswer((_) => fresh.future);
    when(() => fixture.notes.fetchDay(any())).thenAnswer(
      (_) async =>
          healthNotes(null, slot: RecoveryContributorsController.noteSlot),
    );
    when(
      () => fixture.normal.fetchDay(any()),
    ).thenAnswer((_) async => healthYourNormal());
    final controller = RecoveryContributorsController(
      dayKey: healthDayKey,
      metrics: fixture.metrics,
      normal: fixture.normal,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );

    final staleLoad = controller.load();
    final newLoad = controller.setDay('2026-11-29');
    fresh.complete([
      const DayMetric(dayKey: '2026-11-29', sleepMins: 430, readiness: 70),
    ]);
    await newLoad;
    old.complete(recoveryDays());
    await staleLoad;

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.day.value?.dayKey, '2026-11-29');
    expect(controller.readiness, 70);
    expect(controller.status.value, LoadStatus.ready);
  });

  test('a late failure for an old day leaves the new day ready', () async {
    final fixture = RecoveryContributorsFixture.nine();
    final old = Completer<List<DayMetric>>();
    final fresh = Completer<List<DayMetric>>();
    when(
      () => fixture.metrics.fetchRange(from: '2026-11-24', to: '2026-11-30'),
    ).thenAnswer((_) => old.future);
    when(
      () => fixture.metrics.fetchRange(from: '2026-11-23', to: '2026-11-29'),
    ).thenAnswer((_) => fresh.future);
    when(() => fixture.notes.fetchDay(any())).thenAnswer(
      (_) async =>
          healthNotes(null, slot: RecoveryContributorsController.noteSlot),
    );
    when(
      () => fixture.normal.fetchDay(any()),
    ).thenAnswer((_) async => healthYourNormal());
    final controller = RecoveryContributorsController(
      dayKey: healthDayKey,
      metrics: fixture.metrics,
      normal: fixture.normal,
      notes: fixture.notes,
      connectivity: fixture.connectivity,
    );

    final staleLoad = controller.load();
    final newLoad = controller.setDay('2026-11-29');
    fresh.complete([
      const DayMetric(dayKey: '2026-11-29', sleepMins: 430, readiness: 70),
    ]);
    await newLoad;
    old.completeError(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/daily-metrics',
      ),
    );
    await staleLoad;

    expect(controller.status.value, LoadStatus.ready);
    expect(controller.readiness, 70);
  });

  test('a retry sends the same seven-day read again', () async {
    final fixture = RecoveryContributorsFixture.nine();
    final controller = await _load(fixture);
    clearInteractions(fixture.metrics);

    controller.retry();
    await Future<void>.delayed(Duration.zero);

    verify(
      () => fixture.metrics.fetchRange(from: '2026-11-24', to: '2026-11-30'),
    ).called(1);
  });
}
