import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/zepp_sign_in.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/strap/auth/zepp_sign_in_service.dart';

const _baseUrl = 'https://example.test';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';
const _capabilityAsset = 'assets/fixtures/capabilities/zepp-sign-in.json';

void main() {
  group('ZeppSignInCapability', () {
    test('reads and writes the capability flag', () {
      final capability = ZeppSignInCapability.fromJson({'available': false});

      expect(capability.available, isFalse);
      expect(capability.toJson(), {'available': false});
    });
  });

  group('ZeppSignInService', () {
    test('the bundled capability reports sign in is not built', () async {
      final capability = await _service(
        fixtures: _fixtures({_capabilityAsset}),
      ).availability();

      expect(capability.available, isFalse);
    });

    test('a missing capability names the asset', () async {
      await expectLater(
        _service(fixtures: _fixtures({})).availability(),
        throwsA(
          isA<FixtureMissingError>().having(
            (error) => error.asset,
            'asset',
            _capabilityAsset,
          ),
        ),
      );
    });
  });
}

ZeppSignInService _service({required FixtureStore fixtures}) =>
    ZeppSignInService(
      ApiConfigStorage(
        _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
      ),
      dio: Dio(BaseOptions(validateStatus: (_) => true)),
      signer: RequestSigner(
        now: () => 1760000000,
        nonce: () => '00112233445566778899aabbccddeeff',
      ),
    )..fixtures = fixtures;

FixtureStore _fixtures(Set<String> assets) => FixtureStore(
  bundle: _MemoryBundle({
    for (final path in assets) path: File(path).readAsStringSync(),
  }),
);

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
