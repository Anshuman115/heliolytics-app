import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/strap_hr_alerts.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/strap/hr_alerts/strap_hr_alerts_service.dart';

const _baseUrl = 'https://example.test';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  group('StrapHrAlertsService', () {
    test('reads the OpenPencil thresholds from the fixture', () async {
      final service = _service();

      final settings = await service.fetch();

      expect(settings.bandMinBpm, 40);
      expect(settings.bandMaxBpm, 200);
      expect(settings.lowBpm, 45);
      expect(settings.highBpm, 150);
      expect(settings.measuringInterval, HrMeasuringInterval.continuous);
      expect(service.settings.value?.lowBpm, 45);
    });

    test('refuses the fixture when fixtures are not allowed', () async {
      final service = _service()..fixturesAllowed = false;

      await expectLater(
        service.fetch(),
        throwsA(
          isA<CapabilityUnavailable>().having(
            (e) => e.name,
            'name',
            StrapHrAlertsService.capability,
          ),
        ),
      );
    });

    test('a save keeps the value in memory for this session', () async {
      final service = _service();
      await service.fetch();

      final saved = await service.save(
        hrAlertsSettings.copyWith(
          lowBpm: 50,
          measuringInterval: HrMeasuringInterval.every1Min,
        ),
      );

      expect(saved.lowBpm, 50);
      expect(saved.measuringInterval, HrMeasuringInterval.every1Min);
      expect(service.settings.value?.lowBpm, 50);
    });

    test('a save before a read reads the fixture first', () async {
      final service = _service();

      final saved = await service.save(hrAlertsSettings.copyWith(highBpm: 0));

      expect(saved.highBpm, 0);
      expect(service.settings.value?.highBpm, 0);
    });
  });

  group('StrapHrAlerts model', () {
    test('JSON round trip keeps every field', () {
      const settings = StrapHrAlerts(
        bandMinBpm: 40,
        bandMaxBpm: 200,
        lowBpm: 45,
        highBpm: 150,
        measuringInterval: HrMeasuringInterval.every10Min,
      );

      final decoded = StrapHrAlerts.fromJson(settings.toJson());

      expect(decoded.bandMinBpm, 40);
      expect(decoded.bandMaxBpm, 200);
      expect(decoded.lowBpm, 45);
      expect(decoded.highBpm, 150);
      expect(decoded.measuringInterval, HrMeasuringInterval.every10Min);
    });

    test('an unknown interval key fails to parse', () {
      expect(
        () => StrapHrAlerts.fromJson(const {
          'bandMinBpm': 40,
          'bandMaxBpm': 200,
          'lowBpm': 45,
          'highBpm': 150,
          'measuringInterval': 'hourly',
        }),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}

/// The settings the OpenPencil thresholds frame draws.
const StrapHrAlerts hrAlertsSettings = StrapHrAlerts(
  bandMinBpm: 40,
  bandMaxBpm: 200,
  lowBpm: 45,
  highBpm: 150,
  measuringInterval: HrMeasuringInterval.continuous,
);

StrapHrAlertsService _service() => StrapHrAlertsService(
  ApiConfigStorage(
    _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
  ),
)..fixtures = _fixtures();

FixtureStore _fixtures() => FixtureStore(
  bundle: _MemoryBundle({
    for (final path in _assets) path: File(path).readAsStringSync(),
  }),
);

const _assets = ['assets/fixtures/capabilities/strap-hr-alerts.json'];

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
