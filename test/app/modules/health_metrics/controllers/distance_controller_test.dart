import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/distance_day.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/distance_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<DistanceController> _load(DistanceFixture fixture) async {
  final controller = fixture.create();
  await controller.load();
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(resetGetx);

  test('the day total splits 7.3 km into route and step metres', () async {
    final controller = await _load(DistanceFixture.dayTotal());

    expect(controller.pageState, DistancePageState.dayTotal);
    expect(controller.status.value, LoadStatus.ready);
    expect(controller.totalM, 7340);
    expect(controller.totalKm, 7.3);
    expect(controller.routeM, 5120);
    expect(controller.routeKm, 5.1);
    expect(controller.stepM, 2220);
    expect(controller.stepKm, 2.2);
    expect(controller.hasRoute, isTrue);
    expect(controller.routeActivity, isNull);
    expect(controller.hourly, hasLength(3));
    expect(controller.totals30, hasLength(30));
    expect(controller.stepsTotal, 11240);
    expect(controller.strideM, 0.72);
    expect(controller.heightCm, 178);
    expect(controller.dayLabel, 'MON 30 NOV');
    expect(controller.note, 'phone came along');
    expect(controller.savedCopyClock, isNull);
  });

  test('the route hour draws the workout behind it', () async {
    final controller = await _load(DistanceFixture.fromRoute());

    expect(controller.pageState, DistancePageState.fromRoute);
    expect(controller.routeActivity?.sportName, 'Outdoor Running');
    expect(controller.routeStartClock, '07:10');
    expect(controller.routeEndClock, '07:52');
    expect(controller.routeKm, 5.1);
    expect(controller.note, isNull);
  });

  test('a day with no route metres is estimated from steps', () async {
    final controller = await _load(DistanceFixture.estimated());

    expect(controller.pageState, DistancePageState.estimated);
    expect(controller.hasRoute, isFalse);
    expect(controller.routeM, 0);
    expect(controller.routeKm, 0);
    expect(controller.stepM, 7340);
    expect(controller.stepKm, 7.3);
    expect(controller.totalKm, 7.3);
    expect(controller.stepsTotal, 11240);
    expect(controller.heightCm, 178);
  });

  test('one route hour is enough to leave the estimated state', () async {
    final controller = await _load(DistanceFixture.estimated());

    controller.distance.value = const DistanceDay(
      dayKey: healthDayKey,
      totalM: 7340,
      hourly: [
        DistanceHour(hour: 17, routeM: 120, stepM: 6000),
        DistanceHour(hour: 18, stepM: 1220),
      ],
    );

    expect(controller.hasRoute, isTrue);
    expect(controller.pageState, DistancePageState.dayTotal);
  });

  test('the route workout is matched by the day route ids only', () async {
    final controller = await _load(DistanceFixture.fromRoute());

    controller.distance.value = DistanceDay(
      dayKey: healthDayKey,
      totalM: 7340,
      hourly: healthDistanceHours(),
      routeIds: const ['act_other'],
    );
    expect(controller.routeActivity, isNull);
    expect(controller.pageState, DistancePageState.dayTotal);
  });

  test('the saved copy draws the offline state with its sync time', () async {
    final controller = await _load(DistanceFixture.offline());

    expect(controller.pageState, DistancePageState.offline);
    expect(controller.savedCopyClock, '09:40');
    expect(controller.totalKm, 7.3);
    expect(controller.note, isNull);
  });

  test('a failed request draws the failed state', () async {
    final controller = await _load(DistanceFixture.failed());

    expect(controller.pageState, DistancePageState.failed);
    expect(controller.status.value, LoadStatus.failed);
    expect(controller.totalM, isNull);
  });

  test('a not-configured reply draws the failed state', () async {
    final fixture = DistanceFixture.dayTotal();
    final controller = fixture.create();
    when(() => fixture.health.fetchDistance(any())).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.notConfigured,
        path: '/api/distance',
      ),
    );
    await controller.load();

    expect(controller.status.value, LoadStatus.notConfigured);
    expect(controller.pageState, DistancePageState.failed);
  });

  test('a pending request draws the loading state', () async {
    final controller = DistanceFixture.loading().create();

    expect(controller.pageState, DistancePageState.loading);
    expect(controller.status.value, LoadStatus.loading);
  });

  test('a failed steps read leaves the step count at zero', () async {
    final controller = await _load(DistanceFixture.stepsFail());

    expect(controller.pageState, DistancePageState.dayTotal);
    expect(controller.stepsTotal, 0);
    expect(controller.stepKm, 2.2);
  });

  test('a failed activities read falls back to the day total', () async {
    final controller = await _load(DistanceFixture.activitiesFail());

    expect(controller.pageState, DistancePageState.dayTotal);
    expect(controller.hasRoute, isTrue);
    expect(controller.routeActivity, isNull);
  });

  test('a failed profile read leaves the height null', () async {
    final controller = await _load(DistanceFixture.profileFail());

    expect(controller.pageState, DistancePageState.dayTotal);
    expect(controller.heightCm, isNull);
    expect(controller.strideM, 0.72);
  });

  test('a failed note read leaves the note null and the page loaded', () async {
    final controller = await _load(DistanceFixture.notesFail());

    expect(controller.pageState, DistancePageState.dayTotal);
    expect(controller.note, isNull);
  });

  test('the day arrows move the page and the label', () async {
    final controller = await _load(DistanceFixture.dayTotal());

    await controller.nextDay();
    expect(controller.dayKey.value, '2026-12-01');
    expect(controller.dayLabel, 'TUE 1 DEC');

    await controller.previousDay();
    expect(controller.dayKey.value, healthDayKey);
    expect(controller.dayLabel, 'MON 30 NOV');
  });

  test('retry sends the same reads again', () async {
    final fixture = DistanceFixture.fromRoute();
    final controller = await _load(fixture);
    expect(controller.pageState, DistancePageState.fromRoute);
    var days = 0;
    var stepReads = 0;
    var activityReads = 0;
    var noteReads = 0;
    when(() => fixture.health.fetchDistance(any())).thenAnswer((_) async {
      days++;
      return healthDistance();
    });
    when(() => fixture.steps.fetchDay(any())).thenAnswer((_) async {
      stepReads++;
      return healthStepsDay();
    });
    when(() => fixture.activityService.fetchDay(any())).thenAnswer((_) async {
      activityReads++;
      return [healthRouteActivity()];
    });
    when(() => fixture.notes.fetchDay(any())).thenAnswer((_) async {
      noteReads++;
      return healthNotes(null, slot: DistanceController.noteSlot);
    });
    controller.retry();
    await Future<void>.delayed(Duration.zero);

    expect((days, stepReads, activityReads, noteReads), (1, 1, 1, 1));
  });

  test('a slow earlier day does not replace a newer one', () async {
    final fixture = DistanceFixture.fromRoute();
    final slow = Completer<DistanceDay>();
    when(
      () => fixture.health.fetchDistance('2026-11-29'),
    ).thenAnswer((_) => slow.future);
    when(
      () => fixture.health.fetchDistance(healthDayKey),
    ).thenAnswer((_) async => healthDistance());
    final controller = fixture.create();

    controller.dayKey.value = '2026-11-29';
    final earlier = controller.load();
    await controller.setDay(healthDayKey);
    slow.complete(healthDistance(withRoute: false));
    await earlier;

    expect(controller.dayKey.value, healthDayKey);
    expect(controller.hasRoute, isTrue);
    expect(controller.pageState, DistancePageState.fromRoute);
    expect(controller.status.value, LoadStatus.ready);
  });

  test('the next day keeps no old steps or note when its side reads fail', () async {
    final fixture = DistanceFixture.dayTotal();
    final controller = fixture.create();
    await controller.load();
    expect(controller.stepsTotal, 11240);
    expect(controller.note, 'phone came along');

    when(() => fixture.health.fetchDistance('2026-12-01')).thenAnswer(
      (_) async => const DistanceDay(
        dayKey: '2026-12-01',
        totalM: 5000,
        strideM: 0.7,
        routeIds: ['act_01J'],
      ),
    );
    when(() => fixture.steps.fetchDay('2026-12-01')).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/steps',
      ),
    );
    when(() => fixture.activityService.fetchDay('2026-12-01')).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/activities',
      ),
    );
    when(() => fixture.notes.fetchDay('2026-12-01')).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/notes',
      ),
    );

    await controller.setDay('2026-12-01');

    expect(controller.dayKey.value, '2026-12-01');
    expect(controller.totalM, 5000);
    expect(controller.status.value, LoadStatus.ready);
    expect(controller.stepsTotal, 0);
    expect(controller.activities, isEmpty);
    expect(controller.routeActivity, isNull);
    expect(controller.note, isNull);
  });
}
