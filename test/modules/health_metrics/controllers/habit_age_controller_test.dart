import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/data/models/habit_age_week.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/modules/health_metrics/controllers/habit_age_controller.dart';

import '../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<HabitAgeController> _load(HabitAgeFixture fixture) async {
  final controller = fixture.put();
  await controller.load();
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(resetGetx);

  test('an estimate reads the shown day', () async {
    final fixture = HabitAgeFixture.estimate();
    final controller = await _load(fixture);

    expect(controller.pageState, HabitAgePageState.estimate);
    expect(controller.habitAge.value?.age, 31);
    expect(controller.note, 'an estimate, not a verdict');
    verify(() => fixture.health.fetchHabitAge(healthDayKey)).called(2);
  });

  test('the pace word cuts at one year a year', () async {
    final controller = await _load(HabitAgeFixture.estimate());

    for (final (pace, word) in const [
      (0.5, HabitAgePace.slower),
      (1.0, HabitAgePace.same),
      (1.5, HabitAgePace.faster),
      (null, null),
    ]) {
      controller.habitAge.value = healthHabitAge(pace: pace);

      expect(controller.paceWord, word, reason: '$pace');
    }
  });

  test('a withheld week is not an estimate', () async {
    final controller = await _load(
      HabitAgeFixture.withheld(
        HabitAgeWithheldReason.building,
        have: 18,
        need: 30,
      ),
    );

    expect(controller.pageState, HabitAgePageState.withheld);
    expect(controller.paceWord, isNull);
  });

  test('a failed request draws the notice', () async {
    final controller = await _load(HabitAgeFixture.failed());

    expect(controller.pageState, HabitAgePageState.failed);
    expect(controller.status.value, LoadStatus.failed);
    expect(controller.habitAge.value, isNull);
  });

  test('a pending request keeps the loading state', () async {
    final controller = HabitAgeFixture.loading().put();
    await Future<void>.delayed(Duration.zero);

    expect(controller.pageState, HabitAgePageState.loading);
  });

  test('a saved copy draws the offline state with its time', () async {
    final controller = await _load(HabitAgeFixture.offline());

    expect(controller.pageState, HabitAgePageState.offline);
    expect(controller.savedCopyClock, '09:02');
  });

  test('a failed note read leaves the note empty', () async {
    final controller = await _load(HabitAgeFixture.notesFail());

    expect(controller.pageState, HabitAgePageState.estimate);
    expect(controller.note, isNull);
  });

  test('the info sheet opens and closes without leaving the page', () async {
    final controller = await _load(HabitAgeFixture.estimate());

    controller.openInfo();
    expect(controller.infoOpen.value, isTrue);
    expect(controller.pageState, HabitAgePageState.estimate);

    controller.closeInfo();
    expect(controller.infoOpen.value, isFalse);
  });

  group('a late read', () {
    late HabitAgeFixture fixture;
    late Completer<HabitAgeWeek> old;
    late Completer<HabitAgeWeek> fresh;
    late HabitAgeController controller;

    setUp(() {
      fixture = HabitAgeFixture.estimate();
      old = Completer<HabitAgeWeek>();
      fresh = Completer<HabitAgeWeek>();
      controller = HabitAgeController(
        dayKey: healthDayKey,
        healthMetrics: fixture.health,
        notes: fixture.notes,
        connectivity: fixture.connectivity,
      );
      var calls = 0;
      when(() => fixture.health.fetchHabitAge(any())).thenAnswer((_) {
        calls += 1;
        return calls == 1 ? old.future : fresh.future;
      });
      when(() => fixture.notes.fetchDay(any())).thenAnswer(
        (_) async => healthNotes(null, slot: HabitAgeController.noteSlot),
      );
    });

    test('is dropped when a newer read started', () async {
      final staleLoad = controller.load();
      final newLoad = controller.load();
      fresh.complete(healthHabitAge(pace: 0.5));
      await newLoad;
      old.complete(healthHabitAge(pace: 3));
      await staleLoad;

      expect(controller.habitAge.value?.pace, 0.5);
      expect(controller.status.value, LoadStatus.ready);
    });

    test('that fails leaves the newer read ready', () async {
      final staleLoad = controller.load();
      final newLoad = controller.load();
      fresh.complete(healthHabitAge());
      await newLoad;
      old.completeError(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/habit-age',
        ),
      );
      await staleLoad;

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.pageState, HabitAgePageState.estimate);
    });
  });
}
