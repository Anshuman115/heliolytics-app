import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/data/models/vo2_max_day.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/modules/health_metrics/controllers/vo2_max_controller.dart';

import '../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<Vo2MaxController> _load(Vo2MaxFixture fixture) async {
  final controller = fixture.create();
  await controller.load();
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(resetGetx);

  test('a workout value draws its band, workout and trend', () async {
    final controller = await _load(Vo2MaxFixture.value());

    expect(controller.pageState, Vo2MaxPageState.ready);
    expect(controller.day?.source, Vo2MaxOrigin.strapWorkout);
    expect(controller.bandIndex, 2);
    expect(controller.bands, hasLength(5));
    expect(controller.headlineWorkout?.sportName, 'Run');
    expect(controller.sources, hasLength(4));
    expect(controller.hasTrend, isTrue);
    expect(controller.note, 'good for your age');
    expect(controller.savedCopyClock, isNull);
  });

  test('the band index follows the served band label into the scale', () async {
    final controller = await _load(Vo2MaxFixture.value());

    controller.vo2Max.value = Vo2MaxDay(
      dayKey: healthDayKey,
      band: const Vo2MaxBand(label: 'Top', low: 51),
      scale: Vo2MaxScale(bands: healthVo2Bands()),
    );
    expect(controller.bandIndex, 4);

    controller.vo2Max.value = const Vo2MaxDay(
      dayKey: healthDayKey,
      band: Vo2MaxBand(label: 'Top', low: 51),
    );
    expect(controller.bandIndex, isNull);
  });

  test('the sources sheet opens and closes', () async {
    final controller = await _load(Vo2MaxFixture.value());

    controller.openSourceSheet();
    expect(controller.sourceSheetOpen.value, isTrue);

    controller.closeSourceSheet();
    expect(controller.sourceSheetOpen.value, isFalse);
  });

  test('the sources sheet stays closed with no workouts', () async {
    final controller = await _load(
      Vo2MaxFixture.from(Vo2MaxOrigin.profile),
    );

    controller.openSourceSheet();

    expect(controller.sourceSheetOpen.value, isFalse);
    expect(controller.hasTrend, isFalse);
  });

  test('the saved copy draws the offline state with its sync time', () async {
    final controller = await _load(Vo2MaxFixture.offline());

    expect(controller.pageState, Vo2MaxPageState.offline);
    expect(controller.savedCopyClock, '09:40');
  });

  test('a failed note read leaves the note null and the page loaded', () async {
    final controller = await _load(Vo2MaxFixture.notesFail());

    expect(controller.pageState, Vo2MaxPageState.ready);
    expect(controller.note, isNull);
  });

  test('a failed request draws the failed state', () async {
    final controller = await _load(Vo2MaxFixture.failed());

    expect(controller.pageState, Vo2MaxPageState.failed);
    expect(controller.status.value, LoadStatus.failed);
    expect(controller.day, isNull);
  });

  test('a pending request draws the loading state', () async {
    final controller = Vo2MaxFixture.loading().create();

    expect(controller.pageState, Vo2MaxPageState.loading);
  });

  test('retry sends the same reads again', () async {
    final fixture = Vo2MaxFixture.value();
    final controller = await _load(fixture);
    var days = 0;
    var noteReads = 0;
    when(() => fixture.health.fetchVo2Max(any())).thenAnswer((_) async {
      days++;
      return healthVo2Max();
    });
    when(() => fixture.notes.fetchDay(any())).thenAnswer((_) async {
      noteReads++;
      return healthNotes('good for your age', slot: Vo2MaxController.noteSlot);
    });

    controller.retry();
    await Future<void>.delayed(Duration.zero);

    expect((days, noteReads), (1, 1));
  });

  test('a slow earlier day does not replace a newer one', () async {
    final health = MockHealthMetricsService();
    final notes = MockNotesService();
    when(() => notes.fetchDay(any())).thenAnswer(
      (_) async => healthNotes(null, slot: Vo2MaxController.noteSlot),
    );
    final slow = Completer<Vo2MaxDay>();
    when(() => health.fetchVo2Max('2026-11-29')).thenAnswer((_) => slow.future);
    when(
      () => health.fetchVo2Max(healthDayKey),
    ).thenAnswer((_) async => healthVo2Max());
    final controller = Vo2MaxController(
      dayKey: '2026-11-29',
      healthMetrics: health,
      notes: notes,
      connectivity: ConnectivityState(),
    );

    final earlier = controller.load();
    await controller.setDay(healthDayKey);
    slow.complete(healthVo2Max(source: Vo2MaxOrigin.strapLastValid));
    await earlier;

    expect(controller.dayKey.value, healthDayKey);
    expect(controller.day?.source, Vo2MaxOrigin.strapWorkout);
    expect(controller.status.value, LoadStatus.ready);
  });

  test('moving the day closes the sources sheet', () async {
    final controller = await _load(Vo2MaxFixture.value());

    controller.openSourceSheet();
    await controller.setDay('2026-11-29');

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.sourceSheetOpen.value, isFalse);
  });
}
