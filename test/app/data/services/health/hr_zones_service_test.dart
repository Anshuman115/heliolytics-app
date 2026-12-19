import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/utils/hr_zones.dart';
import 'package:heliolytics/app/data/models/hr_zones.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';
import 'package:heliolytics/app/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';

import '../../../../support/hr_zones_support.dart';
import '../../../../support/memory_settings.dart';
import '../../../../support/test_api_config.dart';

class _MockProfile extends Mock implements ProfileService {}

final DateTime _today = DateTime.utc(2026, 12, 16);

class _Harness {
  _Harness({int? ageYears = 30, this.profileFails = false}) {
    when(() => api.demo).thenReturn(false);
    when(() => profile.fetchProfile()).thenAnswer((_) async {
      if (profileFails) throw StateError('profile unavailable');
      return UserProfileDetails(
        birthDate: ageYears == null
            ? null
            : DateTime.utc(_today.year - ageYears, 1, 1),
      );
    });
  }

  final bool profileFails;
  final api = MockHrZonesApi();
  final profile = _MockProfile();

  HrZonesService get service => HrZonesService(
    api: api,
    profile: profile,
    settings: testSettings,
    now: () => _today,
  );

  void serve(Map<String, dynamic> reply) => when(
    () => api.getJsonObject(HrZonesService.path),
  ).thenAnswer((_) async => reply);

  void serveError(int status) =>
      when(() => api.getJsonObject(HrZonesService.path)).thenThrow(
        ApiException(
          type: ApiFailureType.serverError,
          path: HrZonesService.path,
          statusCode: status,
        ),
      );
}

Map<String, dynamic> _served({
  int max = 194,
  String source = 'learned',
  int revision = 42,
  List<num> starts = const [50, 60, 70, 80, 90],
}) => {
  'maxHrBpm': max,
  'source': source,
  'zoneStartsPct': starts,
  'profileRevision': revision,
  'modelVersion': 'hr-max-v1',
  'resolvedAt': '2026-12-15T02:00:00Z',
};

void main() {
  group('server reply', () {
    test(
      'the served shape sets the maximum, source, starts and revision',
      () async {
        final harness = _Harness()
          ..serve(_served(starts: [55, 65, 75, 85, 95]));

        final zones = await harness.service.resolve();

        expect(zones.maxHr, 194);
        expect(zones.source, MaxHrSource.learned);
        expect(zones.zoneStartsPct, [55, 65, 75, 85, 95]);
        expect(zones.revision, 42);
        expect(zones.fromServer, isTrue);
        expect(zones.isEstimate, isFalse);
      },
    );

    test(
      'the old shape {maxHr, source} reads, profile meaning manual',
      () async {
        final harness = _Harness()..serve({'maxHr': 185, 'source': 'profile'});

        final zones = await harness.service.resolve();

        expect(zones.maxHr, 185);
        expect(zones.source, MaxHrSource.manual);
        expect(zones.zoneStartsPct, defaultZoneStartsPct);
        expect(zones.revision, isNull);
      },
    );

    test('invalid zone starts fall back to the defaults', () async {
      final harness = _Harness()..serve(_served(starts: [50, 60, 60, 80, 90]));

      expect(
        (await harness.service.resolve()).zoneStartsPct,
        defaultZoneStartsPct,
      );
    });

    test('a reply with no maximum falls back to the phone estimate', () async {
      final harness = _Harness()..serve({'maxHr': null, 'source': null});

      final zones = await harness.service.resolve();

      expect(zones.maxHr, 187);
      expect(zones.source, MaxHrSource.age);
      expect(zones.fromServer, isFalse);
      expect(zones.isEstimate, isTrue);
    });

    test('an unusable maximum is not taken', () async {
      final harness = _Harness()..serve({'maxHr': 0, 'source': 'age'});

      expect((await harness.service.resolve()).source, MaxHrSource.age);
    });

    test('an older revision never replaces a newer cached one', () async {
      final harness = _Harness()..serve(_served(max: 200, revision: 7));
      await harness.service.resolve();

      harness.serve(_served(max: 180, revision: 6));
      final zones = await harness.service.resolve();

      expect(zones.maxHr, 200);
      expect(zones.revision, 7);
    });

    test('a newer revision replaces the cached one', () async {
      final harness = _Harness()..serve(_served(max: 200, revision: 7));
      await harness.service.resolve();

      harness.serve(_served(max: 205, revision: 8));

      expect((await harness.service.resolve()).maxHr, 205);
    });
  });

  group('offline', () {
    test(
      'the cached reply stands in when the server cannot be reached',
      () async {
        final harness = _Harness()..serve(_served(max: 200, revision: 7));
        await harness.service.resolve();

        harness.serveError(503);
        final zones = await harness.service.resolve();

        expect(zones.maxHr, 200);
        expect(zones.fromServer, isTrue);
      },
    );

    test('age 30 with no server and no cache gives 187, an estimate', () async {
      final harness = _Harness()..serveError(404);

      final zones = await harness.service.resolve();

      expect(zones.maxHr, 187);
      expect(zones.source, MaxHrSource.age);
      expect(zones.isEstimate, isTrue);
    });

    test('a manual maximum wins over age', () async {
      final harness = _Harness()..serveError(404);
      await testSettings.set(HrZonesService.manualKey, 185);

      final zones = await harness.service.resolve();

      expect(zones.maxHr, 185);
      expect(zones.source, MaxHrSource.manual);
      expect(zones.isEstimate, isFalse);
    });

    test('without an age the strap maximum stands in', () async {
      final harness = _Harness(ageYears: null)..serveError(404);
      await testSettings.set(HrZonesService.strapKey, 201);

      final zones = await harness.service.resolve();

      expect(zones.maxHr, 201);
      expect(zones.source, MaxHrSource.strap);
    });

    test('a failed profile read ends at 190', () async {
      final harness = _Harness(profileFails: true)..serveError(404);

      final zones = await harness.service.resolve();

      expect(zones.maxHr, 190);
      expect(zones.source, MaxHrSource.fallback);
    });

    test('demo mode never calls the server', () async {
      final harness = _Harness();
      when(() => harness.api.demo).thenReturn(true);

      expect((await harness.service.resolve()).maxHr, 187);
      verifyNever(() => harness.api.getJsonObject(any()));
    });
  });

  group('resolve', () {
    test('publishes the result on current', () async {
      final harness = _Harness()..serve(_served());
      final service = harness.service;
      expect(service.current.value, isNull);

      await service.resolve();

      expect(service.current.value?.maxHr, 194);
    });

    test('calls made while one is running share it', () async {
      final harness = _Harness()..serve(_served());
      final service = harness.service;

      await Future.wait([service.resolve(), service.resolve()]);

      verify(() => harness.api.getJsonObject(HrZonesService.path)).called(1);
    });
  });

  group('HrZones', () {
    test('round trips through json', () {
      final zones = HrZones.fromJson(_served());

      expect(
        HrZones.fromJson(jsonDecode(jsonEncode(zones.toJson()))).maxHrBpm,
        194,
      );
    });
  });

  group('save', () {
    test('setting a max sends PUT and updates current to manual', () async {
      final harness = _SaveHarness(
        reply: _served(
          max: 185,
          source: 'manual',
          revision: 7,
          starts: [50, 60, 70, 80, 90],
        ),
      );
      harness.service.current.value = _profile(max: 186, source: 'age');

      final saved = await harness.service.save(maxHrBpm: 185);

      expect(saved.maxHr, 185);
      expect(saved.source, MaxHrSource.manual);
      expect(saved.isEstimate, isFalse);
      expect(saved.revision, 7);
      expect(saved.fromServer, isTrue);
      expect(harness.service.current.value?.maxHr, 185);
      expect(harness.service.current.value?.source, MaxHrSource.manual);
      expect(testSettings.getInt(HrZonesService.manualKey), 185);
      expect(harness.sentBody, {
        'maxHrBpm': 185,
        'zoneStartsPct': [50, 60, 70, 80, 90],
      });
    });

    test('the usual 50 to 90 zones send all five whole percentages', () async {
      final harness = _SaveHarness(
        reply: _served(max: 186, source: 'manual', revision: 7),
      );
      harness.service.current.value = _profile(max: 186, source: 'age');

      await harness.service.save(
        maxHrBpm: 186,
        zoneStartsPct: defaultZoneStartsPct,
      );

      expect(harness.sentBody, {
        'maxHrBpm': 186,
        'zoneStartsPct': [50, 60, 70, 80, 90],
      });
    });

    test('custom zones send five whole percentages', () async {
      final harness = _SaveHarness(
        reply: _served(
          max: 186,
          source: 'age',
          revision: 9,
          starts: [50, 60, 75, 80, 90],
        ),
      );
      harness.service.current.value = _profile(max: 186, source: 'age');

      final saved = await harness.service.save(
        maxHrBpm: null,
        zoneStartsPct: [50, 60, 75, 80, 90],
      );

      expect(harness.sentBody, {
        'maxHrBpm': null,
        'zoneStartsPct': [50, 60, 75, 80, 90],
      });
      expect(saved.maxHr, 186);
      expect(saved.source, MaxHrSource.age);
      expect(saved.zoneStartsPct, [50, 60, 75, 80, 90]);
      expect(saved.revision, 9);
      expect(saved.fromServer, isTrue);
    });

    test('stored and cached profile follow the server reply', () async {
      final harness = _SaveHarness(
        reply: _served(
          max: 189,
          source: 'age',
          revision: 12,
          starts: [55, 65, 75, 85, 95],
        ),
      );
      harness.service.current.value = _profile(max: 186, source: 'age');

      final saved = await harness.service.save(
        maxHrBpm: null,
        zoneStartsPct: [50, 60, 75, 80, 90],
      );

      expect(saved.maxHr, 189);
      expect(saved.source, MaxHrSource.age);
      expect(saved.zoneStartsPct, [55, 65, 75, 85, 95]);
      expect(saved.revision, 12);
      expect(saved.fromServer, isTrue);
      expect(harness.service.current.value?.maxHr, 189);
      final cached = HrZoneProfile.fromJson(
        jsonDecode(testSettings.getString(HrZonesService.cacheKey)!)
            as Map<String, dynamic>,
      );
      expect(cached.maxHr, 189);
      expect(cached.source, MaxHrSource.age);
      expect(cached.zoneStartsPct, [55, 65, 75, 85, 95]);
      expect(cached.revision, 12);
      expect(cached.fromServer, isTrue);
    });

    test('a 4xx throws the server message and keeps current', () async {
      final harness = _SaveHarness(
        failStatus: 422,
        failCode: 'invalid_zone_starts',
        failMessage: 'Zone starts must be at least 2 bpm apart',
      );
      harness.service.current.value = _profile(max: 186, source: 'age');

      await expectLater(
        harness.service.save(
          maxHrBpm: null,
          zoneStartsPct: [50, 60, 75, 80, 90],
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'status', 422)
              .having(
                (e) => e.message,
                'message',
                'Zone starts must be at least 2 bpm apart',
              ),
        ),
      );
      expect(harness.service.current.value?.maxHr, 186);
      expect(harness.service.current.value?.zoneStartsPct, defaultZoneStartsPct);
    });

    test('clearing the max removes the manual value and uses the age', () async {
      final harness = _SaveHarness(
        reply: _served(max: 187, source: 'age', revision: 10),
      );
      harness.service.current.value = _profile(max: 185, source: 'manual');
      await testSettings.set(HrZonesService.manualKey, 185);

      final saved = await harness.service.save(maxHrBpm: null);

      expect(harness.sentBody, {
        'maxHrBpm': null,
        'zoneStartsPct': [50, 60, 70, 80, 90],
      });
      expect(saved.source, MaxHrSource.age);
      expect(saved.maxHr, 187);
      expect(saved.revision, 10);
      expect(saved.fromServer, isTrue);
      expect(testSettings.getInt(HrZonesService.manualKey), isNull);
    });

    test('rejects a max outside 120 to 230 and bad zone starts', () async {
      final harness = _SaveHarness();
      harness.service.current.value = _profile(max: 120, source: 'age');

      await expectLater(
        harness.service.save(maxHrBpm: 119),
        throwsArgumentError,
      );
      await expectLater(
        harness.service.save(maxHrBpm: 231),
        throwsArgumentError,
      );
      await expectLater(
        harness.service.save(zoneStartsPct: [50, 51, 52, 70, 80]),
        throwsArgumentError,
      );
      expect(harness.sentBody, isNull);
    });
  });
}

HrZoneProfile _profile({required int max, required String source}) =>
    HrZoneProfile(
      maxHr: max,
      source: MaxHrSource.values.byName(source),
      fromServer: source != 'age',
      revision: 42,
    );

class _SaveHarness {
  _SaveHarness({
    this.failStatus,
    this.failCode,
    this.failMessage,
    Map<String, dynamic>? reply,
  }) : reply = reply ?? _served(max: 185, source: 'manual', revision: 7) {
    when(() => profile.fetchProfile()).thenAnswer(
      (_) async => UserProfileDetails(
        birthDate: DateTime.utc(_today.year - 30, 1, 1),
      ),
    );
    final dio = Dio(BaseOptions(validateStatus: (_) => true));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final raw = options.data;
          if (raw is List<int>) {
            sentBody =
                jsonDecode(utf8.decode(raw)) as Map<String, dynamic>;
          }
          handler.next(options);
        },
      ),
    );
    adapter = DioAdapter(dio: dio);
    adapter.onPut(
      'https://example.test${HrZonesService.path}',
      (server) {
        if (failStatus == null) return server.reply(200, reply);
        return server.reply(failStatus!, {
          'error': {'code': failCode, 'message': failMessage},
        });
      },
      data: Matchers.any,
    );
    api = ApiService(testApiConfig, dio: dio);
  }

  final _MockProfile profile = _MockProfile();
  late final ApiService api;
  late final DioAdapter adapter;
  Map<String, dynamic>? sentBody;
  final int? failStatus;
  final String? failCode;
  final String? failMessage;
  final Map<String, dynamic> reply;

  late final HrZonesService service = HrZonesService(
    api: api,
    profile: profile,
    settings: testSettings,
    now: () => _today,
  );
}
