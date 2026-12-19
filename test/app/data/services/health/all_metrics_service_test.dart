import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/active_minutes_day.dart';
import 'package:heliolytics/app/data/models/breathing_day.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/distance_day.dart';
import 'package:heliolytics/app/data/models/energy.dart';
import 'package:heliolytics/app/data/models/floors_day.dart';
import 'package:heliolytics/app/data/models/heart_points_day.dart';
import 'package:heliolytics/app/data/models/on_your_feet_day.dart';
import 'package:heliolytics/app/data/models/recovery_time.dart';
import 'package:heliolytics/app/data/models/regularity_day.dart';
import 'package:heliolytics/app/data/models/vo2_max_day.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/all_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/energy_service.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/recovery_time_service.dart';

const _dayKey = '2026-12-06';

class _MockDailyMetrics extends Mock implements DailyMetricsService {}

class _MockEnergy extends Mock implements EnergyService {}

class _MockRecoveryTime extends Mock implements RecoveryTimeService {}

class _MockHealthMetrics extends Mock implements HealthMetricsService {}

void main() {
  late _MockDailyMetrics daily;
  late _MockEnergy energy;
  late _MockRecoveryTime recoveryTime;
  late _MockHealthMetrics health;
  late AllMetricsService service;

  setUp(() {
    daily = _MockDailyMetrics();
    energy = _MockEnergy();
    recoveryTime = _MockRecoveryTime();
    health = _MockHealthMetrics();
    service = _serviceFor(daily, energy, recoveryTime, health);
    _stubDefaults(daily, energy, recoveryTime, health);
  });

  test('reads the summary and every metric detail for the day', () async {
    final result = await service.fetchDay(_dayKey);

    expect(result.dayKey, _dayKey);
    expect(result.day?.readiness, 78);
    expect(result.energy?.now, 64);
    expect(result.floors?.total, 12);
    expect(result.onYourFeet?.totals?.onFeetMin, 580);
    verify(() => daily.fetchDay(_dayKey)).called(1);
    verify(() => energy.fetchDay(_dayKey, allowFixture: false)).called(1);
    verify(() => recoveryTime.fetchDay(_dayKey)).called(1);
    verify(() => health.fetchVo2Max(_dayKey, allowFixture: false)).called(1);
    verify(() => health.fetchRegularity(_dayKey)).called(1);
    verify(() => health.fetchBreathing(_dayKey)).called(1);
    verify(
      () => health.fetchHeartPoints(_dayKey, allowFixture: false),
    ).called(1);
    verify(
      () => health.fetchActiveMinutes(_dayKey, allowFixture: false),
    ).called(1);
    verify(() => health.fetchDistance(_dayKey)).called(1);
    verify(() => health.fetchFloors(_dayKey)).called(1);
    verify(() => health.fetchOnYourFeet(_dayKey)).called(1);
  });

  test('every live-only route the server does not serve comes back null', () async {
    const unserved = ApiException(
      type: ApiFailureType.notFound,
      path: '/api/some-route',
    );
    when(
      () => energy.fetchDay(_dayKey, allowFixture: false),
    ).thenThrow(unserved);
    when(
      () => health.fetchVo2Max(_dayKey, allowFixture: false),
    ).thenThrow(unserved);
    when(
      () => health.fetchHeartPoints(_dayKey, allowFixture: false),
    ).thenThrow(unserved);
    when(
      () => health.fetchActiveMinutes(_dayKey, allowFixture: false),
    ).thenThrow(unserved);

    final day = await service.fetchDay(_dayKey);

    expect(day.energy, isNull);
    expect(day.vo2Max, isNull);
    expect(day.heartPoints, isNull);
    expect(day.activeMinutes, isNull);
    expect(day.regularity.dayKey, _dayKey);
    expect(day.breathing.dayKey, _dayKey);
  });

  test('a 404 on recovery time, distance, floors or on your feet fails the day', () async {
    const unserved = ApiException(
      type: ApiFailureType.notFound,
      path: '/api/some-route',
    );
    for (final name in [
      'recovery time',
      'distance',
      'floors',
      'on your feet',
    ]) {
      final d = _MockDailyMetrics();
      final e = _MockEnergy();
      final r = _MockRecoveryTime();
      final h = _MockHealthMetrics();
      _stubDefaults(d, e, r, h);
      if (name == 'recovery time') {
        when(() => r.fetchDay(_dayKey)).thenThrow(unserved);
      } else if (name == 'distance') {
        when(() => h.fetchDistance(_dayKey)).thenThrow(unserved);
      } else if (name == 'floors') {
        when(() => h.fetchFloors(_dayKey)).thenThrow(unserved);
      } else {
        when(() => h.fetchOnYourFeet(_dayKey)).thenThrow(unserved);
      }

      await expectLater(
        _serviceFor(d, e, r, h).fetchDay(_dayKey),
        throwsA(isA<ApiException>()),
        reason: name,
      );
    }
  });

  test('one failed detail fails the day instead of returning a gap', () async {
    when(() => health.fetchBreathing(_dayKey)).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: HealthMetricsService.breathingPath,
      ),
    );

    await expectLater(
      service.fetchDay(_dayKey),
      throwsA(
        isA<ApiException>().having(
          (error) => error.type,
          'type',
          ApiFailureType.serverError,
        ),
      ),
    );
  });

  test('a detail route the server does not serve yet shows no value', () async {
    when(() => health.fetchBreathing(_dayKey)).thenThrow(
      const ApiException(
        type: ApiFailureType.notFound,
        path: HealthMetricsService.breathingPath,
      ),
    );

    final day = await service.fetchDay(_dayKey);

    expect(day.breathing.perHour, isNull);
    expect(day.breathing.dayKey, _dayKey);
  });

  test("the backend's no-such-route 404 shows no value too", () async {
    when(() => health.fetchBreathing(_dayKey)).thenThrow(
      const ApiException(
        type: ApiFailureType.notFound,
        path: HealthMetricsService.breathingPath,
        code: 'not_found',
        message: 'no such route',
      ),
    );

    final day = await service.fetchDay(_dayKey);

    expect(day.breathing.perHour, isNull);
  });

  test('a 404 with another error code still fails the day', () async {
    when(() => health.fetchBreathing(_dayKey)).thenThrow(
      const ApiException(
        type: ApiFailureType.notFound,
        path: HealthMetricsService.breathingPath,
        code: 'day_not_found',
        message: 'no such day',
      ),
    );

    await expectLater(service.fetchDay(_dayKey), throwsA(isA<ApiException>()));
  });
}

AllMetricsService _serviceFor(
  _MockDailyMetrics daily,
  _MockEnergy energy,
  _MockRecoveryTime recoveryTime,
  _MockHealthMetrics health,
) => AllMetricsService(
  dailyMetrics: daily,
  energy: energy,
  recoveryTime: recoveryTime,
  healthMetrics: health,
);

void _stubDefaults(
  _MockDailyMetrics daily,
  _MockEnergy energy,
  _MockRecoveryTime recoveryTime,
  _MockHealthMetrics health,
) {
  when(
    () => daily.fetchDay(_dayKey),
  ).thenAnswer((_) async => const DayMetric(dayKey: _dayKey, readiness: 78));
  when(
    () => energy.fetchDay(_dayKey, allowFixture: false),
  ).thenAnswer((_) async => const EnergyDay(dayKey: _dayKey, now: 64));
  when(
    () => recoveryTime.fetchDay(_dayKey),
  ).thenAnswer((_) async => const RecoveryTime(dayKey: _dayKey));
  when(
    () => health.fetchVo2Max(_dayKey, allowFixture: false),
  ).thenAnswer((_) async => const Vo2MaxDay(dayKey: _dayKey));
  when(
    () => health.fetchRegularity(_dayKey),
  ).thenAnswer((_) async => const RegularityDay(dayKey: _dayKey));
  when(
    () => health.fetchBreathing(_dayKey),
  ).thenAnswer((_) async => const BreathingDay(dayKey: _dayKey));
  when(
    () => health.fetchHeartPoints(_dayKey, allowFixture: false),
  ).thenAnswer((_) async => const HeartPointsDay(dayKey: _dayKey));
  when(
    () => health.fetchActiveMinutes(_dayKey, allowFixture: false),
  ).thenAnswer((_) async => const ActiveMinutesDay(dayKey: _dayKey));
  when(
    () => health.fetchDistance(_dayKey),
  ).thenAnswer((_) async => const DistanceDay(dayKey: _dayKey));
  when(
    () => health.fetchFloors(_dayKey),
  ).thenAnswer((_) async => const FloorsDay(dayKey: _dayKey, total: 12));
  when(
    () => health.fetchOnYourFeet(_dayKey),
  ).thenAnswer(
    (_) async => const OnYourFeetDay(
      dayKey: _dayKey,
      totals: OnYourFeetTotals(onFeetMin: 580),
    ),
  );
}
