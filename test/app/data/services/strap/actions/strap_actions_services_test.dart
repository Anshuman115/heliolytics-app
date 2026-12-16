import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/strap/actions/strap_actions_background_service.dart';
import 'package:heliolytics/app/data/services/strap/actions/strap_restart_service.dart';

const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  group('StrapActionsBackgroundService', () {
    test('reads the OpenPencil values from the fixture', () async {
      final service = _background();

      final found = await service.fetch();

      expect(found.linked, isTrue);
      expect(found.supported, isTrue);
      expect(found.reconnectTries, 5);
      expect(found.reconnectDelaySeconds, 8);
      expect(service.background.value?.reconnectTries, 5);
    });

    test('refuses the fixture when fixtures are not allowed', () async {
      final service = _background()..fixturesAllowed = false;

      await expectLater(
        service.fetch(),
        throwsA(
          isA<CapabilityUnavailable>().having(
            (e) => e.name,
            'name',
            StrapActionsBackgroundService.capability,
          ),
        ),
      );
      expect(service.background.value, isNull);
    });

    test('setLinked changes the link and keeps the rest', () async {
      final service = _background();
      await service.fetch();

      final next = await service.setLinked(false);

      expect(next.linked, isFalse);
      expect(next.supported, isTrue);
      expect(next.reconnectTries, 5);
      expect(next.reconnectDelaySeconds, 8);
      expect(service.background.value?.linked, isFalse);
    });

    test('setLinked before a read reads the fixture first', () async {
      final service = _background();

      final next = await service.setLinked(false);

      expect(next.linked, isFalse);
      expect(next.reconnectTries, 5);
    });

    test(
      'a refused fixture leaves setLinked failing, value unchanged',
      () async {
        final service = _background()..fixturesAllowed = false;

        await expectLater(
          service.setLinked(true),
          throwsA(isA<CapabilityUnavailable>()),
        );
        expect(service.background.value, isNull);
      },
    );
  });

  group('StrapRestartService', () {
    test('read returns the time the OpenPencil draws', () async {
      final found = await _restart().read();

      expect(found.backInSeconds, 30);
    });

    test('restart answers like read and sends nothing', () async {
      final found = await _restart().restart();

      expect(found.backInSeconds, 30);
    });

    test('read refuses the fixture when fixtures are not allowed', () async {
      final service = _restart()..fixturesAllowed = false;

      await expectLater(service.read(), throwsA(isA<CapabilityUnavailable>()));
    });

    test('refuses the fixture when fixtures are not allowed', () async {
      final service = _restart()..fixturesAllowed = false;

      await expectLater(
        service.restart(),
        throwsA(
          isA<CapabilityUnavailable>().having(
            (e) => e.name,
            'name',
            StrapRestartService.capability,
          ),
        ),
      );
    });
  });
}

ApiConfigStorage _config() => ApiConfigStorage(
  _MemoryStore({'api_base_url': 'https://example.test', 'api_key': _apiKey}),
);

StrapActionsBackgroundService _background() =>
    StrapActionsBackgroundService(_config())
      ..fixtures = _fixtures(
        'assets/fixtures/capabilities/strap-actions-background.json',
      );

StrapRestartService _restart() =>
    StrapRestartService(_config())
      ..fixtures = _fixtures('assets/fixtures/capabilities/strap-restart.json');

FixtureStore _fixtures(String path) =>
    FixtureStore(bundle: _MemoryBundle({path: File(path).readAsStringSync()}));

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
