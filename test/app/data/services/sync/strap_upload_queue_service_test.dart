import 'dart:io';

import '../../../../support/memory_asset_bundle.dart';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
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

  });
}

StrapUploadQueueService _service() => StrapUploadQueueService(
  ApiConfig.parse(_baseUrl, _apiKey),
)..fixtures = _fixtures();

FixtureStore _fixtures() => FixtureStore(
  bundle: MemoryAssetBundle({
    for (final path in _assets) path: File(path).readAsStringSync(),
  }),
);

const _assets = ['assets/fixtures/capabilities/strap-upload-queue.json'];

