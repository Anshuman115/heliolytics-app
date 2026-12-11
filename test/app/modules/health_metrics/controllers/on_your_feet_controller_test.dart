import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/on_your_feet_day.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/on_your_feet_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<OnYourFeetController> _load(OnYourFeetFixture fixture) async {
  final controller = fixture.put();
  await controller.load();
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(resetGetx);

  test('a loaded day reads every posture total', () async {
    final controller = await _load(OnYourFeetFixture.loaded());

    expect(controller.pageState, OnYourFeetPageState.loaded);
    expect(controller.status.value, LoadStatus.ready);
    expect(controller.onFeetMin, 580);
    expect(controller.walkMin, 130);
    expect(controller.standMin, 438);
    expect(controller.runMin, 12);
    expect(controller.sitMin, 365);
    expect(controller.longestSitMin, 135);
    expect(controller.longSit, isFalse);
    expect(controller.longestSitClock, '14:00');
    expect(controller.recordedMin, 945);
    expect(controller.offWristMin, 0);
    expect(controller.offWristGaps, isEmpty);
    expect(controller.note, isNull);
    expect(controller.dayLabel, 'MON 30 NOV');
  });

  test('the chart reads one stack per hour', () async {
    final controller = await _load(OnYourFeetFixture.loaded());

    final hours = controller.postureHours;
    expect(hours.length, 24);
    expect(hours[7].runMin, 7);
    expect(hours[7].walkMin, 10);
    expect(hours[7].standMin, 22);
    expect(hours[7].sitMin, 16);
    expect(hours[17].runMin, 5);
    expect(hours[17].walkMin, 18);
    expect(hours[17].standMin, 22);
    expect(hours[17].sitMin, 12);
    expect(hours[4].runMin + hours[4].sitMin, 0);
    expect(controller.lastRecordedHour, 22);
  });

  test('a long sitting day wins over the loaded state', () async {
    final controller = await _load(OnYourFeetFixture.longSittingDay());

    expect(controller.pageState, OnYourFeetPageState.longSittingDay);
    expect(controller.longSit, isTrue);
    expect(controller.onFeetMin, 365);
    expect(controller.longestSitMin, 220);
    expect(controller.longestSitClock, '13:00');
    expect(controller.note, 'move a little');
  });

  test(
    'an off-wrist stretch draws the strap off state in local minutes',
    () async {
      final controller = await _load(OnYourFeetFixture.strapOff());

      expect(controller.pageState, OnYourFeetPageState.strapOff);
      expect(controller.offWristMin, 180);
      expect(controller.offWristGaps, hasLength(1));
      expect(controller.offWristGaps.single.startMinute, 13 * 60);
      expect(controller.offWristGaps.single.endMinute, 16 * 60);
      expect(controller.longestSitMin, isNull);
      expect(controller.longestSitClock, isNull);
      for (var hour = 13; hour <= 15; hour++) {
        final row = controller.postureHours[hour];
        expect(row.runMin + row.walkMin + row.standMin + row.sitMin, 0);
      }
    },
  );

  test('a day with nothing classified draws the empty card', () async {
    final controller = await _load(OnYourFeetFixture.noData());

    expect(controller.pageState, OnYourFeetPageState.noData);
    expect(controller.totals, isNull);
    expect(controller.onFeetMin, isNull);
    expect(controller.walkMin, isNull);
    expect(controller.standMin, isNull);
    expect(controller.runMin, isNull);
    expect(controller.sitMin, isNull);
    expect(controller.longestSitMin, isNull);
    expect(controller.longSit, isFalse);
    expect(controller.recordedMin, 0);
    expect(controller.lastRecordedHour, isNull);
    expect(controller.postureHours[0].sitMin, 0);
  });

  test('a zero recorded day with totals still counts as empty', () async {
    final controller = await _load(OnYourFeetFixture.loaded());
    controller.day.value = const OnYourFeetDay(
      dayKey: healthDayKey,
      totals: OnYourFeetTotals(walkMin: 30, onFeetMin: 30),
      coverage: OnYourFeetCoverage(),
    );

    expect(controller.pageState, OnYourFeetPageState.noData);
  });

  test('a long sitting day is chosen before an off-wrist day', () async {
    final controller = await _load(OnYourFeetFixture.strapOff());
    controller.day.value = OnYourFeetDay(
      dayKey: healthDayKey,
      totals: const OnYourFeetTotals(longSit: true, onFeetMin: 290),
      coverage: const OnYourFeetCoverage(recordedMin: 400),
      offWrist: [
        OnYourFeetOffWrist(
          startedAt: healthIst(13, 0),
          endedAt: healthIst(16, 0),
        ),
      ],
      hourly: const [OnYourFeetHour(hour: 5, runMin: 7)],
    );

    expect(controller.pageState, OnYourFeetPageState.longSittingDay);

    controller.day.value = OnYourFeetDay(
      dayKey: healthDayKey,
      totals: const OnYourFeetTotals(onFeetMin: 290),
      coverage: const OnYourFeetCoverage(recordedMin: 400),
      offWrist: [
        OnYourFeetOffWrist(
          startedAt: healthIst(13, 0),
          endedAt: healthIst(16, 0),
        ),
      ],
    );
    expect(controller.pageState, OnYourFeetPageState.strapOff);
  });

  test('hours the server did not send carry no minutes', () async {
    final controller = await _load(OnYourFeetFixture.loaded());
    controller.day.value = const OnYourFeetDay(
      dayKey: healthDayKey,
      totals: OnYourFeetTotals(onFeetMin: 7),
      coverage: OnYourFeetCoverage(recordedMin: 7),
      hourly: [
        OnYourFeetHour(hour: 5, runMin: 7),
        OnYourFeetHour(hour: 25, runMin: 9),
      ],
    );

    expect(controller.postureHours, hasLength(24));
    expect(controller.postureHours[5].runMin, 7);
    expect(controller.postureHours[6].runMin, 0);
    expect(controller.lastRecordedHour, 5);
  });

  test('a failed request draws the failure state', () async {
    final controller = await _load(OnYourFeetFixture.failed());

    expect(controller.pageState, OnYourFeetPageState.failed);
    expect(controller.status.value, LoadStatus.failed);
  });

  test('a missing key draws the failure state too', () async {
    final fixture = OnYourFeetFixture.loaded();
    final controller = fixture.put();
    await controller.load();
    when(() => fixture.metrics.fetchOnYourFeet(any())).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.notConfigured,
        path: '/api/on-your-feet',
      ),
    );

    await controller.load();

    expect(controller.status.value, LoadStatus.notConfigured);
    expect(controller.day.value, isNotNull);
    expect(controller.pageState, OnYourFeetPageState.failed);
  });

  test('a pending request keeps the loading state', () async {
    final controller = OnYourFeetFixture.loading().put();
    await Future<void>.delayed(Duration.zero);

    expect(controller.pageState, OnYourFeetPageState.loading);
    expect(controller.status.value, LoadStatus.loading);
  });

  test('a failed note read leaves the note empty', () async {
    final controller = await _load(OnYourFeetFixture.notesFail());

    expect(controller.pageState, OnYourFeetPageState.loaded);
    expect(controller.note, isNull);
  });

  test('moving the day reads it again', () async {
    final controller = await _load(OnYourFeetFixture.loaded());

    await controller.setDay('2026-11-29');

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.dayLabel, 'SUN 29 NOV');
  });

  test('a late reply for an old day never replaces the new day', () async {
    final fixture = OnYourFeetFixture.loaded();
    final old = Completer<OnYourFeetDay>();
    final fresh = Completer<OnYourFeetDay>();
    when(
      () => fixture.metrics.fetchOnYourFeet('2026-11-30'),
    ).thenAnswer((_) => old.future);
    when(
      () => fixture.metrics.fetchOnYourFeet('2026-11-29'),
    ).thenAnswer((_) => fresh.future);
    when(() => fixture.notes.fetchDay(any())).thenAnswer(
      (_) async => healthNotes(null, slot: OnYourFeetController.noteSlot),
    );
    final controller = OnYourFeetController(
      dayKey: '2026-11-30',
      metrics: fixture.metrics,
      notes: fixture.notes,
    );

    final staleLoad = controller.load();
    final newLoad = controller.setDay('2026-11-29');
    fresh.complete(
      const OnYourFeetDay(
        dayKey: '2026-11-29',
        totals: OnYourFeetTotals(onFeetMin: 300),
        coverage: OnYourFeetCoverage(recordedMin: 400),
      ),
    );
    await newLoad;
    old.complete(fixture.day!);
    await staleLoad;

    expect(controller.dayKey.value, '2026-11-29');
    expect(controller.onFeetMin, 300);
    expect(controller.status.value, LoadStatus.ready);
  });

  test('a late failure for an old day leaves the new day ready', () async {
    final fixture = OnYourFeetFixture.loaded();
    final old = Completer<OnYourFeetDay>();
    final fresh = Completer<OnYourFeetDay>();
    when(
      () => fixture.metrics.fetchOnYourFeet('2026-11-30'),
    ).thenAnswer((_) => old.future);
    when(
      () => fixture.metrics.fetchOnYourFeet('2026-11-29'),
    ).thenAnswer((_) => fresh.future);
    when(() => fixture.notes.fetchDay(any())).thenAnswer(
      (_) async => healthNotes(null, slot: OnYourFeetController.noteSlot),
    );
    final controller = OnYourFeetController(
      dayKey: '2026-11-30',
      metrics: fixture.metrics,
      notes: fixture.notes,
    );

    final staleLoad = controller.load();
    final newLoad = controller.setDay('2026-11-29');
    fresh.complete(
      const OnYourFeetDay(
        dayKey: '2026-11-29',
        totals: OnYourFeetTotals(onFeetMin: 300),
        coverage: OnYourFeetCoverage(recordedMin: 400),
      ),
    );
    await newLoad;
    old.completeError(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/on-your-feet',
      ),
    );
    await staleLoad;

    expect(controller.day.value?.dayKey, '2026-11-29');
    expect(controller.status.value, LoadStatus.ready);
  });
}
