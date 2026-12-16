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
const _accountAsset = 'assets/fixtures/capabilities/zepp-sign-in-account.json';
const _goodKey = '8d334e725b1ac6f0d77b02e89c41a3f2';

void main() {
  group('ZeppSignInCapability', () {
    test('reads and writes the capability flag', () {
      final capability = ZeppSignInCapability.fromJson({'available': false});

      expect(capability.available, isFalse);
      expect(capability.toJson(), {'available': false});
    });
  });

  group('ZeppAccount', () {
    test('a device without a key leaves the key out when written', () {
      const device = ZeppDevice(name: 'Helio strap', mac: 'C8:0F:10:AB:A3:F2');

      expect(device.toJson(), {
        'name': 'Helio strap',
        'mac': 'C8:0F:10:AB:A3:F2',
      });
      expect(ZeppDevice.fromJson(device.toJson()).authKey, isNull);
    });

    test('an account round trips through json', () {
      final json = {
        'devices': [
          {
            'name': 'Helio strap',
            'mac': 'C8:0F:10:AB:A3:F2',
            'authKey': _goodKey,
          },
          {'name': 'Spare', 'mac': 'C8:0F:10:AB:A3:F3'},
        ],
      };

      expect(ZeppAccount.fromJson(json).toJson(), json);
    });

    test('the keyed device is the first one with a usable key', () {
      const account = ZeppAccount(
        devices: [
          ZeppDevice(name: 'No key', mac: 'A'),
          ZeppDevice(name: 'Short key', mac: 'B', authKey: 'a3f2'),
          ZeppDevice(
            name: 'Not hex',
            mac: 'C',
            authKey: 'zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz',
          ),
          ZeppDevice(name: 'First good', mac: 'D', authKey: _goodKey),
          ZeppDevice(name: 'Second good', mac: 'E', authKey: _goodKey),
        ],
      );

      expect(account.keyedDevice?.name, 'First good');
    });

    test('an account with no devices or no usable key has no keyed device', () {
      expect(const ZeppAccount(devices: []).keyedDevice, isNull);
      expect(
        const ZeppAccount(
          devices: [ZeppDevice(name: 'No key', mac: 'A')],
        ).keyedDevice,
        isNull,
      );
    });

    test('a key in capitals or with spaces round trips as Zepp sent it', () {
      const device = ZeppDevice(
        name: 'Helio strap',
        mac: 'A',
        authKey: ' 8D334E725B1AC6F0D77B02E89C41A3F2 ',
      );

      expect(device.hasKey, isTrue);
      expect(device.authKey, ' 8D334E725B1AC6F0D77B02E89C41A3F2 ');
    });
  });

  group('ZeppSignInFailure', () {
    test('has the two OpenPencil failures and no message to leak', () {
      const ZeppSignInFailure wrong = ZeppWrongPassword();
      const ZeppSignInFailure offline = ZeppNoConnection();

      expect(
        [wrong, offline].map(
          (failure) => switch (failure) {
            ZeppWrongPassword() => 'wrong',
            ZeppNoConnection() => 'offline',
          },
        ),
        ['wrong', 'offline'],
      );
      expect(wrong.toString(), "Instance of 'ZeppWrongPassword'");
      expect(offline.toString(), "Instance of 'ZeppNoConnection'");
    });
  });

  group('ZeppSignInService', () {
    test('sign in returns the fixture account with one keyed strap', () async {
      final account = await _service(
        fixtures: _fixtures({_accountAsset}),
      ).signIn(email: 'anshu@example.com', password: 'secret-pass');

      expect(account.devices, hasLength(1));
      final device = account.keyedDevice!;
      expect(device.name, 'Helio strap');
      expect(device.mac, 'C8:0F:10:AB:A3:F2');
      expect(device.authKey, _goodKey);
    });

    test('sign in sends nothing anywhere', () async {
      final adapter = _CountingAdapter();
      final service = _service(
        fixtures: _fixtures({_accountAsset}),
        adapter: adapter,
      );

      await service.signIn(email: 'anshu@example.com', password: 'secret-pass');

      expect(adapter.requests, 0);
    });

    test('a missing account fixture names the asset', () async {
      await expectLater(
        _service(
          fixtures: _fixtures({}),
        ).signIn(email: 'anshu@example.com', password: 'secret-pass'),
        throwsA(
          isA<FixtureMissingError>().having(
            (error) => error.asset,
            'asset',
            _accountAsset,
          ),
        ),
      );
    });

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

ZeppSignInService _service({
  required FixtureStore fixtures,
  HttpClientAdapter? adapter,
}) => ZeppSignInService(
  ApiConfigStorage(
    _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
  ),
  dio: Dio(BaseOptions(validateStatus: (_) => true))
    ..httpClientAdapter = adapter ?? _CountingAdapter(),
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

/// Counts the requests that reach the network layer.
class _CountingAdapter implements HttpClientAdapter {
  int requests = 0;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests++;
    return ResponseBody.fromString('{}', 200);
  }
}
