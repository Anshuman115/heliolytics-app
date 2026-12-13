import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _baseUrl = 'https://example.test';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  group('ProfileService.fetchProfile', () {
    test('parses the served profile and its settings fields', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet('$_baseUrl/api/profile', (server) {
        server.reply(200, {
          'name': 'Ada',
          'birthDate': '1995-04-12',
          'sex': 'female',
          'heightCm': 171.5,
          'weightKg': 62,
          'units': 'imperial',
          'timeFormat': '12h',
          'weekStart': 'sunday',
          'activityLevel': 'mid',
          'onBetaBlockers': true,
          'pregnant': false,
          'sleepNeedMin': 440,
          'sleepNeedSource': 'profile',
          'sleepNeedAgeRangeMin': 420,
          'sleepNeedAgeRangeMax': 540,
        });
      });

      final details = await _service(dio).fetchProfile();

      expect(details.name, 'Ada');
      expect(details.birthDate, DateTime.utc(1995, 4, 12));
      expect(details.sex, 'female');
      expect(details.heightCm, 171.5);
      expect(details.weightKg, 62);
      expect(details.units, 'imperial');
      expect(details.timeFormat, '12h');
      expect(details.weekStart, 'sunday');
      expect(details.activityLevel, 'mid');
      expect(details.onBetaBlockers, isTrue);
      expect(details.pregnant, isFalse);
      expect(details.sleepNeedMin, 440);
      expect(details.sleepNeedSource, 'profile');
      expect(details.sleepNeedAgeRangeMin, 420);
      expect(details.sleepNeedAgeRangeMax, 540);

      final profile = details.profile;
      expect(profile.name, 'Ada');
      expect(profile.birthDate, DateTime.utc(1995, 4, 12));
      expect(profile.heightCm, 171.5);
      expect(profile.weightKg, 62);
    });

    test('a 404 without a code reads the route fixture', () async {
      final dio = _dio();
      DioAdapter(
        dio: dio,
      ).onGet('$_baseUrl/api/profile', (server) => server.reply(404, null));

      final details = await _service(dio, fixtures: _fixtures()).fetchProfile();

      expect(details.name, 'Anshuman');
      expect(details.birthDate, DateTime.utc(1990, 4, 12));
      expect(details.heightCm, 178);
      expect(details.weightKg, 74);
      expect(details.units, 'metric');
      expect(details.sleepNeedMin, 480);
      expect(details.sleepNeedAgeRangeMin, 420);
      expect(details.sleepNeedAgeRangeMax, 540);
    });

    test('a server error is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(
        dio: dio,
      ).onGet('$_baseUrl/api/profile', (server) => server.reply(500, null));

      await expectLater(
        _service(dio, fixtures: _fixtures()).fetchProfile(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.serverError,
          ),
        ),
      );
    });

    test('demo mode falls back to the route fixture', () async {
      final service = _service(_dio(), fixtures: _fixtures())..demo = true;

      final details = await service.fetchProfile();

      expect(details.name, 'Anshuman');
      expect(details.profile.heightCm, 178);
    });
  });
}

Dio _dio() => Dio(BaseOptions(validateStatus: (_) => true));

ProfileService _service(Dio dio, {FixtureStore? fixtures}) => ProfileService(
  ApiConfigStorage(
    _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
  ),
  phone: UserProfileStorage(_MemoryStore({})),
  dio: dio,
  signer: RequestSigner(
    now: () => 1760000000,
    nonce: () => '00112233445566778899aabbccddeeff',
  ),
)..fixtures = fixtures ?? _fixtures();

FixtureStore _fixtures() => FixtureStore(
  bundle: _MemoryBundle({
    for (final path in _assets) path: File(path).readAsStringSync(),
  }),
);

const _assets = ['assets/fixtures/routes/profile.json'];

class _MemoryBundle extends CachingAssetBundle {
  _MemoryBundle(this.values);

  final Map<String, String> values;

  @override
  Future<ByteData> load(String key) async {
    final value = values[key];
    if (value == null) {
      throw FlutterError('Unable to load asset: $key');
    }
    return ByteData.sublistView(utf8.encode(value));
  }
}

class _MemoryStore implements AuthKeyStore {
  _MemoryStore(this.values);

  final Map<String, String> values;

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}
