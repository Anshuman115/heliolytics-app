import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/strap/firmware/strap_firmware_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _baseUrl = 'https://example.test';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  group('StrapFirmwareService', () {
    test('reads the versions and the progress from the fixture', () async {
      final service = _service();

      final firmware = await service.fetch();

      expect(firmware.installedVersion, 'v2.1.8');
      expect(firmware.availableVersion, 'v2.2.0');
      expect(firmware.hasUpdate, isTrue);
      expect(firmware.downloadBytes, 3400000);
      expect(firmware.installMinutes, 4);
      expect(firmware.releaseNote, 'Better sleep detection');
      expect(firmware.installPct, 58);
      expect(firmware.lastCheckedAt, DateTime.utc(2026, 12, 13, 9));
      expect(service.firmware.value?.installedVersion, 'v2.1.8');
    });

    test('refuses the fixture when fixtures are not allowed', () async {
      final service = _service()..fixturesAllowed = false;

      await expectLater(
        service.fetch(),
        throwsA(
          isA<CapabilityUnavailable>().having(
            (e) => e.name,
            'name',
            StrapFirmwareService.capability,
          ),
        ),
      );
    });

    test('a check records when it ran and keeps the offered version', () async {
      final service = _service();
      await service.fetch();

      final next = await service.check(at: DateTime.utc(2026, 12, 14, 7));

      expect(next.lastCheckedAt, DateTime.utc(2026, 12, 14, 7));
      expect(next.availableVersion, 'v2.2.0');
      expect(service.firmware.value?.lastCheckedAt, DateTime.utc(2026, 12, 14, 7));
    });

    test('a check before a read still reads the fixture', () async {
      final service = _service();

      final next = await service.check(at: DateTime.utc(2026, 12, 14, 7));

      expect(next.installedVersion, 'v2.1.8');
      expect(next.lastCheckedAt, DateTime.utc(2026, 12, 14, 7));
    });

    test('installing runs the offered version at full progress', () async {
      final service = _service();
      await service.fetch();

      final next = await service.install();

      expect(next.installedVersion, 'v2.2.0');
      expect(next.installPct, 100);
      expect(next.error, isNull);
      expect(next.hasUpdate, isFalse);
      expect(service.firmware.value?.installedVersion, 'v2.2.0');
    });

    test('retrying after a failure installs again', () async {
      final service = _service();
      await service.fetch();

      final next = await service.retry();

      expect(next.installedVersion, 'v2.2.0');
      expect(next.installPct, 100);
    });
  });
}

StrapFirmwareService _service() => StrapFirmwareService(
  ApiConfigStorage(
    _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
  ),
)..fixtures = _fixtures();

FixtureStore _fixtures() => FixtureStore(
  bundle: _MemoryBundle({
    for (final path in _assets) path: File(path).readAsStringSync(),
  }),
);

const _assets = ['assets/fixtures/capabilities/strap-firmware.json'];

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
