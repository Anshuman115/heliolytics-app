import 'dart:io';

import '../../../../support/memory_asset_bundle.dart';
import '../../../../support/test_server.dart';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/api/fixture_store.dart';
import 'package:heliolytics/data/services/strap/actions/strap_actions_background_service.dart';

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
}

ServerConnection _config() => testServer();

StrapActionsBackgroundService _background() =>
    StrapActionsBackgroundService(_config())
      ..fixtures = _fixtures(
        'assets/fixtures/capabilities/strap-actions-background.json',
      );

FixtureStore _fixtures(String path) => FixtureStore(
  bundle: MemoryAssetBundle({path: File(path).readAsStringSync()}),
);
