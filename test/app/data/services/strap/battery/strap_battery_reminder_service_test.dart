import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/strap/battery/strap_battery_reminder_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _baseUrl = 'https://example.test';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  group('StrapBatteryReminderService', () {
    test(
      'reads the enabled state and the last send from the fixture',
      () async {
        final service = _service();

        final reminder = await service.fetch();

        expect(reminder.enabled, isTrue);
        expect(reminder.sentAt, DateTime.utc(2026, 12, 11, 8, 55));
        expect(service.reminder.value?.enabled, isTrue);
      },
    );

    test('refuses the fixture when fixtures are not allowed', () async {
      final service = _service()..fixturesAllowed = false;

      await expectLater(
        service.fetch(),
        throwsA(
          isA<CapabilityUnavailable>().having(
            (e) => e.name,
            'name',
            StrapBatteryReminderService.capability,
          ),
        ),
      );
    });

    test('turning it off keeps the last send', () async {
      final service = _service();
      await service.fetch();

      final next = await service.setEnabled(false);

      expect(next.enabled, isFalse);
      expect(next.sentAt, DateTime.utc(2026, 12, 11, 8, 55));
      expect(service.reminder.value?.enabled, isFalse);
    });

    test('turning it on before a read still reads the fixture', () async {
      final service = _service();

      final next = await service.setEnabled(false);

      expect(next.enabled, isFalse);
      expect(next.sentAt, DateTime.utc(2026, 12, 11, 8, 55));
    });

    test('snooze moves the last send to the given time', () async {
      final service = _service();
      await service.fetch();

      final next = await service.setSnoozed(at: DateTime.utc(2026, 12, 11, 15));

      expect(next.enabled, isTrue);
      expect(next.sentAt, DateTime.utc(2026, 12, 11, 15));
    });
  });
}

StrapBatteryReminderService _service() => StrapBatteryReminderService(
  ApiConfigStorage(
    _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
  ),
)..fixtures = _fixtures();

FixtureStore _fixtures() => FixtureStore(
  bundle: _MemoryBundle({
    for (final path in _assets) path: File(path).readAsStringSync(),
  }),
);

const _assets = ['assets/fixtures/capabilities/strap-battery-reminder.json'];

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
