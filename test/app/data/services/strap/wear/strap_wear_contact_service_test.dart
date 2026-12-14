import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/strap_wear_contact.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/strap/wear/strap_wear_contact_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _baseUrl = 'https://example.test';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  group('StrapWearContactService', () {
    test('reads contact and the reminder from the fixture', () async {
      final service = _service();

      final contact = await service.fetch();

      expect(contact.contactScore, 5);
      expect(contact.reminderEnabled, isTrue);
      expect(service.contact.value?.contactScore, 5);
    });

    test('refuses the fixture when fixtures are not allowed', () async {
      final service = _service()..fixturesAllowed = false;

      await expectLater(
        service.fetch(),
        throwsA(
          isA<CapabilityUnavailable>().having(
            (e) => e.name,
            'name',
            StrapWearContactService.capability,
          ),
        ),
      );
    });

    test('turning the reminder off keeps contact', () async {
      final service = _service();
      await service.fetch();

      final next = await service.setReminderEnabled(false);

      expect(next.reminderEnabled, isFalse);
      expect(next.contactScore, 5);
      expect(service.contact.value?.reminderEnabled, isFalse);
    });

    test('turning it on before a read still reads the fixture', () async {
      final service = _service();

      final next = await service.setReminderEnabled(true);

      expect(next.reminderEnabled, isTrue);
      expect(next.contactScore, 5);
    });
  });

  group('StrapWearContact', () {
    test('round-trips through JSON keeping the nulls out', () {
      final contact = StrapWearContact(
        contactScore: 2,
        weakSince: DateTime.utc(2026, 12, 11, 4, 30),
        reminderEnabled: true,
      );

      final json = contact.toJson();

      expect(json['contactScore'], 2);
      expect(json.containsKey('reminderBuzzedAt'), isFalse);

      final back = StrapWearContact.fromJson(json);
      expect(back.contactScore, 2);
      expect(back.weakSince, DateTime.utc(2026, 12, 11, 4, 30));
      expect(back.reminderEnabled, isTrue);
      expect(back.reminderBuzzedAt, isNull);
    });
  });
}

StrapWearContactService _service() => StrapWearContactService(
  ApiConfigStorage(
    _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
  ),
)..fixtures = _fixtures();

FixtureStore _fixtures() => FixtureStore(
  bundle: _MemoryBundle({
    for (final path in _assets) path: File(path).readAsStringSync(),
  }),
);

const _assets = ['assets/fixtures/capabilities/strap-wear-contact.json'];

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
