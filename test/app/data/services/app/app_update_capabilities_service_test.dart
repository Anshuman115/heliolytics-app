import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/app_release.dart';
import 'package:heliolytics/app/data/models/app_update_capability.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/app/app_update_capabilities_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _baseUrl = 'https://example.test';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

final _release = AppRelease.fromJson({
  'version': '1.9.2',
  'apkUrl': 'https://example.invalid/app-1.9.2.apk',
  'sizeBytes': 24300000,
  'sha256': 'aa',
  'signingCert': 'sha256:11aa22bb33cc',
});

void main() {
  group('AppUpdateCapabilitiesService', () {
    test('a debug build outside demo refuses to download', () async {
      final service = _service();

      await expectLater(
        service.download(_release),
        throwsA(
          isA<CapabilityUnavailable>().having(
            (e) => e.name,
            'name',
            AppUpdateCapabilitiesService.downloadCapability,
          ),
        ),
        reason: 'a sample must never look like a real download',
      );
    });

    test('a release build refuses to install', () async {
      final service = _service()..fixturesAllowed = false;

      await expectLater(
        service.install(_release),
        throwsA(
          isA<CapabilityUnavailable>().having(
            (e) => e.name,
            'name',
            AppUpdateCapabilitiesService.installCapability,
          ),
        ),
        reason: 'a sample must never look like a real install',
      );
    });

    test('a demo build reports the downloaded APK checked out', () async {
      final service = _service()..demo = true;

      final found = await service.download(_release);

      expect(found.downloadedBytes, 24300000);
      expect(found.checksumMatches, isTrue);
      expect(found.signatureMatches, isTrue);
      expect(found.isReady, isTrue);
      expect(found.isFailed, isFalse);
    });

    test('a demo build reports the install finished', () async {
      final service = _service()..demo = true;

      final found = await service.install(_release);

      expect(found.installed, isTrue);
      expect(found.isReady, isFalse);
    });

    test('a reply without the checks reads false', () {
      final found = AppUpdateCapability.fromJson({'downloadedBytes': 10});

      expect(found.checksumMatches, isFalse);
      expect(found.signatureMatches, isFalse);
      expect(found.installAllowed, isFalse);
      expect(found.isReady, isFalse);
    });

    test('a demo download reports its progress once', () async {
      final service = _service()..demo = true;
      final seen = <int>[];

      await service.download(_release, onProgress: seen.add);

      expect(seen, [24300000]);
    });

    test('installAllowed reads the install sample', () async {
      final service = _service()..demo = true;

      expect(await service.installAllowed(), isTrue);
    });

    test('installAllowed outside demo is unavailable, not true', () async {
      final service = _service();

      await expectLater(
        service.installAllowed(),
        throwsA(isA<CapabilityUnavailable>()),
      );
    });

    test('a checksum mismatch is a failure, not a ready install', () {
      final found = AppUpdateCapability.fromJson({
        'downloadedBytes': 7000000,
        'checksumMatches': false,
        'signatureMatches': true,
        'installAllowed': true,
        'installed': false,
        'error': 'checksum_mismatch',
      });

      expect(found.isFailed, isTrue);
      expect(found.isReady, isFalse);
    });

    test('a phone that blocks installs is not ready', () {
      final found = AppUpdateCapability.fromJson({
        'downloadedBytes': 24300000,
        'checksumMatches': true,
        'signatureMatches': true,
        'installAllowed': false,
      });

      expect(found.isReady, isFalse);
      expect(found.isFailed, isFalse);
    });
  });
}

AppUpdateCapabilitiesService _service() => AppUpdateCapabilitiesService(
  ApiConfigStorage(
    _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
  ),
  signer: RequestSigner(
    now: () => 1760000000,
    nonce: () => '00112233445566778899aabbccddeeff',
  ),
)..fixtures = _fixtures();

FixtureStore _fixtures() => FixtureStore(
  bundle: _MemoryBundle({
    for (final path in _assets) path: File(path).readAsStringSync(),
  }),
);

const _assets = [
  'assets/fixtures/capabilities/app-update-download.json',
  'assets/fixtures/capabilities/app-update-install.json',
];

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
