import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/strap_alarm_slots.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/strap/alarms/strap_alarm_service.dart';

const _baseUrl = 'https://example.test';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  group('StrapAlarmService', () {
    test('reads the three OpenPencil slots from the fixture', () async {
      final service = _service();

      final slots = await service.fetch();

      expect(slots.slots, hasLength(3));
      expect(slots.slots.first.time, '06:30');
      expect(slots.slots.first.daysMask, '1111100');
      expect(slots.slots[1].time, '08:00');
      expect(slots.slots[2].enabled, isFalse);
      expect(service.slots.value?.slots, hasLength(3));
    });

    test('refuses the fixture when fixtures are not allowed', () async {
      final service = _service()..fixturesAllowed = false;

      await expectLater(
        service.fetch(),
        throwsA(
          isA<CapabilityUnavailable>().having(
            (e) => e.name,
            'name',
            StrapAlarmService.capability,
          ),
        ),
      );
    });

    test('a toggle changes one slot and keeps the rest', () async {
      final service = _service();
      await service.fetch();

      final next = await service.setSlotEnabled('slot-2', false);

      expect(next.slots[1].enabled, isFalse);
      expect(next.slots[0].enabled, isTrue);
      expect(service.slots.value?.slots[1].enabled, isFalse);
    });

    test('a toggle before a read reads the fixture first', () async {
      final service = _service();

      final next = await service.setSlotEnabled('slot-3', true);

      expect(next.slots, hasLength(3));
      expect(next.slots[2].enabled, isTrue);
    });

    test('a toggle of an unknown id changes nothing', () async {
      final service = _service();
      await service.fetch();

      final next = await service.setSlotEnabled('x', true);

      expect(next.slots, hasLength(3));
      expect(next.toJson(), (await service.fetch()).toJson());
    });

    test('saving a new slot adds it, saving a known one replaces it', () async {
      final service = _service();
      await service.fetch();

      final added = await service.saveSlot(
        const StrapAlarmSlot(
          id: 'slot-4',
          time: '21:00',
          daysMask: '1111111',
          enabled: true,
        ),
      );
      expect(added.slots, hasLength(4));

      final replaced = await service.saveSlot(
        added.slots.first.copyWith(time: '07:00'),
      );
      expect(replaced.slots, hasLength(4));
      expect(replaced.slots.first.time, '07:00');
    });

    test('deleting one slot and all slots', () async {
      final service = _service();
      await service.fetch();

      final left = await service.deleteSlot('slot-1');
      expect(left.slots.map((slot) => slot.id), ['slot-2', 'slot-3']);

      final none = await service.deleteAll();
      expect(none.slots, isEmpty);
      expect(service.slots.value?.slots, isEmpty);
    });
  });
}

StrapAlarmService _service() => StrapAlarmService(
  ApiConfigStorage(
    _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
  ),
)..fixtures = _fixtures();

FixtureStore _fixtures() => FixtureStore(
  bundle: _MemoryBundle({
    for (final path in _assets) path: File(path).readAsStringSync(),
  }),
);

const _assets = ['assets/fixtures/capabilities/strap-alarms.json'];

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
