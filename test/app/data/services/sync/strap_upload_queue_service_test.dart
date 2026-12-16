import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/strap_upload_queue.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/sync/strap_upload_queue_service.dart';

const _baseUrl = 'https://example.test';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  group('StrapUploadQueueService', () {
    test('reads the three OpenPencil nights from the fixture', () async {
      final service = _service();

      final queue = await service.fetch();

      expect(queue.nights.map((night) => night.date), [
        '2026-11-29',
        '2026-11-28',
        '2026-11-27',
      ]);
      expect(queue.nights.map((night) => night.bytes), [
        1800000,
        2100000,
        1400000,
      ]);
      expect(queue.nights.first.kinds, ['sleep', 'hr', 'steps']);
      expect(queue.lastNights, hasLength(7));
      expect(queue.lastNights.every((day) => day.sent), isTrue);
      expect(queue.wifiOnly, isTrue);
      expect(queue.uploadAfterSync, isTrue);
      expect(queue.connection, UploadConnection.wifi);
      expect(service.queue.value?.nights, hasLength(3));
    });

    test('refuses the fixture when fixtures are not allowed', () async {
      final service = _service()..fixturesAllowed = false;

      await expectLater(
        service.fetch(),
        throwsA(
          isA<CapabilityUnavailable>().having(
            (e) => e.name,
            'name',
            StrapUploadQueueService.capability,
          ),
        ),
      );
    });

    test('a Wi-Fi only write keeps the rest', () async {
      final service = _service();
      await service.fetch();

      final next = await service.setWifiOnly(false);

      expect(next.wifiOnly, isFalse);
      expect(next.uploadAfterSync, isTrue);
      expect(next.nights, hasLength(3));
      expect(service.queue.value?.wifiOnly, isFalse);
    });

    test(
      'an upload after sync write before a read reads the fixture first',
      () async {
        final service = _service();

        final next = await service.setUploadAfterSync(false);

        expect(next.uploadAfterSync, isFalse);
        expect(next.wifiOnly, isTrue);
        expect(next.nights, hasLength(3));
      },
    );
  });
}

StrapUploadQueueService _service() => StrapUploadQueueService(
  ApiConfigStorage(
    _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
  ),
)..fixtures = _fixtures();

FixtureStore _fixtures() => FixtureStore(
  bundle: _MemoryBundle({
    for (final path in _assets) path: File(path).readAsStringSync(),
  }),
);

const _assets = ['assets/fixtures/capabilities/strap-upload-queue.json'];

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
