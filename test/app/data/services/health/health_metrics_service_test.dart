import 'dart:io';

import '../../../../support/memory_asset_bundle.dart';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/active_minutes_day.dart';
import 'package:heliolytics/app/data/models/breathing_day.dart';
import 'package:heliolytics/app/data/models/distance_day.dart';
import 'package:heliolytics/app/data/models/floors_day.dart';
import 'package:heliolytics/app/data/models/heart_points_day.dart';
import 'package:heliolytics/app/data/models/on_your_feet_day.dart';
import 'package:heliolytics/app/data/models/regularity_day.dart';
import 'package:heliolytics/app/data/models/vo2_max_day.dart';
import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';

const _baseUrl = 'https://example.test';
const _dayKey = '2026-12-06';
const _weekStart = '2026-11-30';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

typedef _Fetch = Future<Object> Function(HealthMetricsService service);

/// One route the All metrics list reads.
class _RouteCase {
  const _RouteCase({
    required this.name,
    required this.path,
    required this.response,
    required this.fetch,
    required this.checkServed,
    this.checkFixture,
  });

  final String name;
  final String path;
  final Map<String, dynamic> response;
  final _Fetch fetch;
  final void Function(Object value) checkServed;
  final void Function(Object value)? checkFixture;
}

final _cases = <_RouteCase>[
  _RouteCase(
    name: 'vo2 max',
    path: HealthMetricsService.vo2MaxPath,
    response: {
      'dayKey': _dayKey,
      'value': 46.0,
      'unit': 'ml/kg/min',
      'sourceWorkoutIds': ['act_01J'],
      'band': {'label': 'Above average', 'low': 41, 'high': 49},
      'reason': null,
      'scale': {
        'caption': 'FOR MEN 30–39',
        'bands': [
          {'label': 'Low', 'low': null, 'high': 38},
          {'label': 'Fair', 'low': 38, 'high': 42},
          {'label': 'Good', 'low': 42, 'high': 47},
          {'label': 'Great', 'low': 47, 'high': 51},
          {'label': 'Top', 'low': 51, 'high': null},
        ],
      },
      'fitnessAgeYears': 34,
      'sources': [
        {'dayKey': '2026-11-30', 'value': 46.0, 'sportName': 'Run'},
      ],
      'totals30': [
        {'dayKey': '2026-11-07', 'value': 44.6, 'classification': 'new'},
      ],
    },
    fetch: (service) => service.fetchVo2Max(_dayKey),
    checkServed: (value) {
      final day = value as Vo2MaxDay;
      expect(day.value, 46.0);
      expect(day.band?.label, 'Above average');
      expect(day.reason, isNull);
      expect(day.sourceWorkoutIds, ['act_01J']);
      expect(day.scale?.caption, 'FOR MEN 30–39');
      expect(day.scale?.bands, hasLength(5));
      expect(day.scale?.bands.last.high, isNull);
      expect(day.fitnessAgeYears, 34);
      expect(day.sources.single.sportName, 'Run');
      expect(day.totals30.single.classification, Vo2MaxDayWeight.newEstimate);
    },
    checkFixture: (value) {
      final day = value as Vo2MaxDay;
      expect(day.value, 46.4);
      expect(day.band?.low, 42);
      expect(day.band?.label, 'Good');
      expect(day.scale?.caption, 'FOR MEN 30–39');
      expect(day.scale?.bands.first.low, isNull);
      expect(day.fitnessAgeYears, 34);
      expect(day.sources, hasLength(4));
      expect(day.sources.last.sportName, 'Run');
      expect(day.totals30, hasLength(30));
      expect(day.totals30.last.classification, Vo2MaxDayWeight.carried);
    },
  ),
  _RouteCase(
    name: 'regularity',
    path: HealthMetricsService.regularityPath,
    response: {
      'dayKey': _dayKey,
      'index': 82,
      'nightsUsed': 7,
      'minNights': 5,
      'usual': {'onset': '23:10', 'wake': '06:40'},
      'nights': [
        for (var i = 6; i >= 0; i--)
          {
            'dayKey': shiftDayKey(_dayKey, -i),
            'onset': '23:02',
            'wake': '06:31',
            'score': i == 0 ? 78 : 70,
          },
      ],
      'series30': [
        for (var i = 29; i >= 0; i--)
          {'dayKey': shiftDayKey(_dayKey, -i), 'score': i == 0 ? 81 : 74},
      ],
    },
    fetch: (service) => service.fetchRegularity(_dayKey),
    checkServed: (value) {
      final day = value as RegularityDay;
      expect(day.index, 82);
      expect(day.nightsUsed, 7);
      expect(day.usual?.onset, '23:10');
      expect(day.nights, hasLength(7));
      expect(day.nights.first.dayKey, '2026-11-30');
      expect(day.nights.last.score, 78);
      expect(day.series30, hasLength(30));
      expect(day.series30.first.dayKey, '2026-11-07');
      expect(day.series30.first.score, 74);
      expect(day.series30.last.dayKey, _dayKey);
      expect(day.series30.last.score, 81);
    },
  ),
  _RouteCase(
    name: 'breathing',
    path: HealthMetricsService.breathingPath,
    response: {
      'dayKey': _dayKey,
      'events': 3,
      'perHour': 3.0,
      'band': {'low': 0.8, 'high': 2.4},
      'nights7': [
        for (var i = 6; i >= 0; i--)
          {'dayKey': shiftDayKey(_dayKey, -i), 'perHour': i == 0 ? 3.0 : 1.9},
      ],
      'reason': null,
    },
    fetch: (service) => service.fetchBreathing(_dayKey),
    checkServed: (value) {
      final day = value as BreathingDay;
      expect(day.events, 3);
      expect(day.perHour, 3.0);
      expect(day.nights7, hasLength(7));
      expect(day.nights7.first.dayKey, '2026-11-30');
      expect(day.nights7.last.dayKey, _dayKey);
      expect(day.nights7.last.perHour, 3.0);
      expect(day.reason, isNull);
    },
  ),
  _RouteCase(
    name: 'heart points',
    path: HealthMetricsService.heartPointsPath,
    response: {
      'dayKey': _dayKey,
      'points': 38,
      'total7': 86,
      'aim': 100,
      'sources': [
        {'kind': 'workout', 'label': 'Outdoor run', 'points': 11},
      ],
      'days7': [
        {'dayKey': '2026-11-30', 'points': 12},
        {'dayKey': _dayKey, 'points': 38},
      ],
      'series30': [
        {'dayKey': '2026-11-07', 'total7': 74},
      ],
    },
    fetch: (service) => service.fetchHeartPoints(_dayKey),
    checkServed: (value) {
      final day = value as HeartPointsDay;
      expect(day.points, 38);
      expect(day.total7, 86);
      expect(day.sources.single.points, 11);
      expect(day.days7, hasLength(2));
      expect(day.days7.last.dayKey, _dayKey);
      expect(day.days7.last.points, 38);
    },
    checkFixture: (value) {
      final day = value as HeartPointsDay;
      expect(day.points, 14);
      expect(day.aim, 100);
      expect(day.days7, hasLength(7));
      expect(day.days7.last.points, 14);
    },
  ),
  _RouteCase(
    name: 'active minutes',
    path: HealthMetricsService.activeMinutesPath,
    response: {
      'dayKey': _dayKey,
      'moderate': 38,
      'vigorous': 8,
      'hourly': [
        {'hour': 7, 'moderate': 14, 'vigorous': 0},
      ],
      'total7': 164,
      'aim': 150,
      'fromHrMin': 9,
      'aimMetOn': _dayKey,
      'days7': [
        {'dayKey': '2026-11-30', 'moderate': 20, 'vigorous': 4},
        {'dayKey': _dayKey, 'moderate': 38, 'vigorous': 8},
      ],
      'series30': [
        {'dayKey': '2026-11-07', 'total7': 140},
      ],
    },
    fetch: (service) => service.fetchActiveMinutes(_dayKey),
    checkServed: (value) {
      final day = value as ActiveMinutesDay;
      expect(day.moderate, 38);
      expect(day.vigorous, 8);
      expect(day.total7, 164);
      expect(day.hourly.single.hour, 7);
      expect(day.fromHrMin, 9);
      expect(day.aimMetOn, _dayKey);
      expect(day.days7.last.vigorous, 8);
    },
    checkFixture: (value) {
      final day = value as ActiveMinutesDay;
      expect(day.moderate, 38);
      expect(day.vigorous, 12);
      expect(day.aim, 150);
      expect(day.fromHrMin, 12);
      expect(day.aimMetOn, '2026-12-05');
      expect(day.days7, hasLength(7));
    },
  ),
  _RouteCase(
    name: 'distance',
    path: HealthMetricsService.distancePath,
    response: {
      'dayKey': _dayKey,
      'totalM': 8400,
      'hourly': [
        {'hour': 17, 'routeM': 5120, 'stepM': 340},
      ],
      'strideM': 0.72,
      'routeIds': ['act_01J'],
      'totals30': [
        {'dayKey': '2026-11-07', 'm': 6120, 'classification': 'long'},
      ],
    },
    fetch: (service) => service.fetchDistance(_dayKey),
    checkServed: (value) {
      final day = value as DistanceDay;
      expect(day.totalM, 8400);
      expect(day.strideM, 0.72);
      expect(day.hourly.single.routeM, 5120);
      expect(day.routeIds, ['act_01J']);
      expect(day.totals30.single.classification, DistanceDayBand.long);
    },
    checkFixture: (value) {
      final day = value as DistanceDay;
      expect(day.totalM, 7340);
      expect(day.hourly, hasLength(3));
      expect(day.totals30, hasLength(30));
      expect(day.totals30.first.classification, DistanceDayBand.usual);
      expect(day.totals30.last.classification, DistanceDayBand.long);
    },
  ),
  _RouteCase(
    name: 'on your feet',
    path: HealthMetricsService.onYourFeetPath,
    response: {
      'dayKey': _dayKey,
      'totals': {
        'walkMin': 140,
        'standMin': 420,
        'runMin': 10,
        'sitMin': 330,
        'onFeetMin': 570,
        'longestSitMin': 95,
        'longestSitStartedAt': '2026-12-06T09:15:00Z',
        'longSit': true,
      },
      'coverage': {'recordedMin': 900, 'offWristMin': 60},
      'offWrist': [
        {
          'startedAt': '2026-12-06T07:00:00Z',
          'endedAt': '2026-12-06T08:00:00Z',
        },
      ],
      'hourly': [
        {'hour': 7, 'runMin': 0, 'walkMin': 15, 'standMin': 30, 'sitMin': 0},
      ],
    },
    fetch: (service) => service.fetchOnYourFeet(_dayKey),
    checkServed: (value) {
      final day = value as OnYourFeetDay;
      expect(day.totals?.onFeetMin, 570);
      expect(day.totals?.longestSitMin, 95);
      expect(day.totals?.longSit, isTrue);
      expect(day.coverage?.recordedMin, 900);
      expect(day.offWrist.single.endedAt, DateTime.utc(2026, 12, 6, 8));
      expect(day.hourly.single.standMin, 30);
    },
    checkFixture: (value) {
      final day = value as OnYourFeetDay;
      expect(day.totals?.walkMin, 130);
      expect(day.totals?.longSit, isFalse);
      expect(day.hourly, hasLength(24));
      expect(day.offWrist.single.startedAt, DateTime.utc(2026, 11, 30, 7, 30));
    },
  ),
  _RouteCase(
    name: 'floors',
    path: HealthMetricsService.floorsPath,
    response: {
      'dayKey': _dayKey,
      'total': 3,
      'goal': 10,
      'goalMetAt': null,
      'asOfAt': '2026-12-06T09:40:00Z',
      'hourly': [
        {'hour': 8, 'floors': 2},
        {'hour': 9, 'floors': 1},
      ],
      'totals30': [
        {'dayKey': '2026-11-07', 'floors': 9, 'classification': 'close'},
      ],
    },
    fetch: (service) => service.fetchFloors(_dayKey),
    checkServed: (value) {
      final day = value as FloorsDay;
      expect(day.total, 3);
      expect(day.goal, 10);
      expect(day.goalMetAt, isNull);
      expect(day.asOfAt, DateTime.utc(2026, 12, 6, 9, 40));
      expect(day.hourly, hasLength(2));
      expect(day.totals30.single.classification, 'close');
    },
    checkFixture: (value) {
      final day = value as FloorsDay;
      expect(day.total, 12);
      expect(day.goal, 10);
      expect(day.goalMetAt, DateTime.utc(2026, 11, 30, 4, 12));
      expect(day.hourly, hasLength(24));
      expect(day.totals30, hasLength(4));
    },
  ),
];

void main() {
  group('HealthMetricsService', () {
    for (final route in _cases) {
      group(route.name, () {
        test('parses the served day', () async {
          final dio = _dio();
          DioAdapter(dio: dio).onGet(
            '$_baseUrl${route.path}?date=$_dayKey',
            (server) => server.reply(200, route.response),
          );

          final value = await route.fetch(_service(dio));

          route.checkServed(value);
        });

        if (route.checkFixture == null) {
          test('a 404 throws a not-found error', () async {
            final dio = _dio();
            DioAdapter(dio: dio).onGet(
              '$_baseUrl${route.path}?date=$_dayKey',
              (server) => server.reply(404, null),
            );

            await expectLater(
              route.fetch(_service(dio, fixtures: _fixtures())),
              throwsA(
                isA<ApiException>().having(
                  (error) => error.type,
                  'type',
                  ApiFailureType.notFound,
                ),
              ),
            );
          });
        } else {
          test('a 404 without a code reads the route fixture', () async {
            final dio = _dio();
            DioAdapter(dio: dio).onGet(
              '$_baseUrl${route.path}?date=$_dayKey',
              (server) => server.reply(404, null),
            );

            final value = await route.fetch(
              _service(dio, fixtures: _fixtures()),
            );

            route.checkFixture!(value);
          });
        }

        test('a server error is not replaced by the fixture', () async {
          final dio = _dio();
          DioAdapter(dio: dio).onGet(
            '$_baseUrl${route.path}?date=$_dayKey',
            (server) => server.reply(500, null),
          );

          await expectLater(
            route.fetch(_service(dio, fixtures: _fixtures())),
            throwsA(
              isA<ApiException>().having(
                (error) => error.type,
                'type',
                ApiFailureType.serverError,
              ),
            ),
          );
        });
      });
    }

    test('allowFixture false leaves the four live-only routes unserved', () async {
      for (final (path, fetch) in <
        (String, Future<Object> Function(HealthMetricsService))
      >[
        (
          HealthMetricsService.vo2MaxPath,
          (s) => s.fetchVo2Max(_dayKey, allowFixture: false),
        ),
        (
          HealthMetricsService.heartPointsPath,
          (s) => s.fetchHeartPoints(_dayKey, allowFixture: false),
        ),
        (
          HealthMetricsService.activeMinutesPath,
          (s) => s.fetchActiveMinutes(_dayKey, allowFixture: false),
        ),
        (
          HealthMetricsService.distancePath,
          (s) => s.fetchDistance(_dayKey, allowFixture: false),
        ),
      ]) {
        final dio = _dio();
        DioAdapter(dio: dio).onGet(
          '$_baseUrl$path?date=$_dayKey',
          (server) => server.reply(404, null),
        );

        await expectLater(
          fetch(_service(dio, fixtures: _fixtures())),
          throwsA(
            isA<ApiException>().having(
              (error) => error.isUnservedRoute,
              'isUnservedRoute',
              isTrue,
            ),
          ),
        );
      }
    });

    test('a regularity reply without series30 keeps an empty strip', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl${HealthMetricsService.regularityPath}?date=$_dayKey',
        (server) {
          server.reply(200, {
            'dayKey': _dayKey,
            'index': 72,
            'nightsUsed': 7,
            'minNights': 5,
          });
        },
      );

      final day = await _service(dio).fetchRegularity(_dayKey);

      expect(day.series30, isEmpty);
    });

    test('a breathing reply without a value keeps the band', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl${HealthMetricsService.breathingPath}?date=$_dayKey',
        (server) {
          server.reply(200, {
            'dayKey': _dayKey,
            'events': null,
            'perHour': null,
            'band': {'low': 2.5, 'high': 5.5},
            'nights7': [
              for (var i = 6; i >= 0; i--)
                {'dayKey': shiftDayKey(_dayKey, -i), 'perHour': null},
            ],
            'reason': 'no value last night',
          });
        },
      );

      final day = await _service(dio).fetchBreathing(_dayKey);

      expect(day.events, isNull);
      expect(day.perHour, isNull);
      expect(day.band!.low, 2.5);
      expect(day.nights7, hasLength(7));
      expect(day.nights7.last.dayKey, _dayKey);
      expect(day.nights7.last.perHour, isNull);
      expect(day.reason, 'no value last night');
    });
  });

  group('Habit Age', () {
    test('parses the served week and its coverage', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl${HealthMetricsService.habitAgePath}?weekStart=$_weekStart',
        (server) {
          server.reply(200, {
            'weekStart': _weekStart,
            'age': 33.1,
            'low': 31.4,
            'high': 34.8,
            'pace': 0.8,
            'habits': [
              {
                'key': 'strength',
                'label': 'Strength',
                'reason': 'None recorded',
              },
              {
                'key': 'sleep',
                'label': 'Time asleep',
                'effectYears': 0,
                'input': '7h 46m a night',
              },
            ],
            'withheld': null,
            'nextUpdate': '2026-12-07',
            'wornDays': {'n': 30, 'of': 30},
            'fullDays': {'n': 20, 'of': 20},
            'sleepNights': {'n': 7, 'of': 7},
          });
        },
      );

      final week = await _service(dio).fetchHabitAge(_weekStart);

      expect(week.age, 33.1);
      expect(week.pace, 0.8);
      expect(week.hasEstimate, isTrue);
      expect(week.habits, hasLength(2));
      expect(week.habits.first.reason, 'None recorded');
      expect(week.habits.first.effectYears, isNull);
      expect(week.habits.last.effectYears, 0);
      expect(week.habits.last.input, '7h 46m a night');
      expect(week.wornDays?.isComplete, isTrue);
      expect(week.withheld, isNull);
    });

    test('a withheld week keeps its coverage', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl${HealthMetricsService.habitAgePath}?weekStart=$_weekStart',
        (server) {
          server.reply(200, {
            'weekStart': _weekStart,
            'habits': [
              {'key': 'resting_hr', 'label': 'Resting HR'},
            ],
            'withheld': 'not_enough_data',
            'nextUpdate': '2026-12-07',
            'fullDays': {'n': 12, 'of': 20},
            'sleepNights': {'n': 5, 'of': 7},
          });
        },
      );

      final week = await _service(dio).fetchHabitAge(_weekStart);

      expect(week.hasEstimate, isFalse);
      expect(week.age, isNull);
      expect(week.withheld, 'not_enough_data');
      expect(week.fullDays?.n, 12);
      expect(week.fullDays?.of, 20);
      expect(week.sleepNights?.n, 5);
      expect(week.wornDays, isNull);
    });

    test('a 404 without a code reads the route fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl${HealthMetricsService.habitAgePath}?weekStart=$_weekStart',
        (server) => server.reply(404, null),
      );

      final week = await _service(
        dio,
        fixtures: _fixtures(),
      ).fetchHabitAge(_weekStart);

      expect(week.weekStart, _weekStart);
      expect(week.age, 34.2);
      expect(week.low, 32.8);
      expect(week.habits.single.label, 'Sleep');
      expect(week.habits.single.effectYears, -1.4);
      expect(week.wornDays?.n, 30);
      expect(week.nextUpdate, '2026-12-07');
    });

    test('a server error is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl${HealthMetricsService.habitAgePath}?weekStart=$_weekStart',
        (server) => server.reply(500, null),
      );

      await expectLater(
        _service(dio, fixtures: _fixtures()).fetchHabitAge(_weekStart),
        throwsA(
          isA<ApiException>().having(
            (error) => error.type,
            'type',
            ApiFailureType.serverError,
          ),
        ),
      );
    });
  });
}

Dio _dio() => Dio(BaseOptions(validateStatus: (_) => true));

HealthMetricsService _service(Dio dio, {FixtureStore? fixtures}) =>
    HealthMetricsService(
      ApiConfig.parse(_baseUrl, _apiKey),
      dio: dio,
      signer: RequestSigner(
        now: () => 1760000000,
        nonce: () => '00112233445566778899aabbccddeeff',
      ),
    )..fixtures = fixtures ?? _fixtures();

FixtureStore _fixtures() => FixtureStore(
  bundle: MemoryAssetBundle({
    for (final path in _assets) path: File(path).readAsStringSync(),
  }),
);

const _assets = [
  'assets/fixtures/routes/vo2max.json',
  'assets/fixtures/routes/heart-points.json',
  'assets/fixtures/routes/active-minutes.json',
  'assets/fixtures/routes/distance.json',
  'assets/fixtures/routes/floors.json',
  'assets/fixtures/routes/on-your-feet.json',
  'assets/fixtures/routes/habit-age.json',
];
