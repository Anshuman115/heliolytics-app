import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/strap_off_body_reminder.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/strap/off_body/strap_off_body_service.dart';

const _baseUrl = 'https://example.test';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  group('StrapOffBodyService', () {
    test('reads the OpenPencil on setting from the fixture', () async {
      final service = _service();

      final reminder = await service.fetch();

      expect(reminder.buzz, isTrue);
      expect(reminder.phoneNote, isTrue);
      expect(reminder.onWristAt, '2026-11-30T01:42:00.000Z');
      expect(service.reminder.value?.buzz, isTrue);
    });

    test('refuses the fixture when fixtures are not allowed', () async {
      final service = _service()..fixturesAllowed = false;

      await expectLater(
        service.fetch(),
        throwsA(
          isA<CapabilityUnavailable>().having(
            (e) => e.name,
            'name',
            StrapOffBodyService.capability,
          ),
        ),
      );
    });

    test('a buzz toggle changes the buzz and keeps the note', () async {
      final service = _service();
      await service.fetch();

      final next = await service.setBuzz(false);

      expect(next.buzz, isFalse);
      expect(next.phoneNote, isTrue);
      expect(service.reminder.value?.buzz, isFalse);
    });

    test('a note toggle changes the note and keeps the buzz', () async {
      final service = _service();
      await service.fetch();

      final next = await service.setPhoneNote(false);

      expect(next.phoneNote, isFalse);
      expect(next.buzz, isTrue);
    });

    test('a toggle before a read reads the fixture first', () async {
      final service = _service();

      final next = await service.setBuzz(false);

      expect(next.buzz, isFalse);
      expect(next.phoneNote, isTrue);
    });

    test('the model round trips', () async {
      final service = _service();
      final reminder = await service.fetch();

      final parsed = StrapOffBodyReminder.fromJson(reminder.toJson());

      expect(parsed.toJson(), reminder.toJson());
    });
  });
}

StrapOffBodyService _service() => StrapOffBodyService(
  ApiConfigStorage(
    _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
  ),
)..fixtures = _fixtures();

FixtureStore _fixtures() => FixtureStore(
  bundle: _MemoryBundle({
    for (final path in _assets) path: File(path).readAsStringSync(),
  }),
);

const _assets = ['assets/fixtures/capabilities/strap-off-body-reminder.json'];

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
