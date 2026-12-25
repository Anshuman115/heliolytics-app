import '../../../support/memory_asset_bundle.dart';
import '../../../support/test_server.dart';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/services/api/api_service.dart';
import 'package:heliolytics/data/services/api/fixture_store.dart';

const _capabilityAsset = 'assets/fixtures/capabilities/steps.json';

void main() {
  test('a non-object fixture names the asset and the reason', () async {
    final store = FixtureStore(
      bundle: MemoryAssetBundle({_capabilityAsset: '[1, 2]'}),
    );

    final error = await _thrown(() => store.capability('steps'));

    expect(error, isA<FixtureMissingError>());
    expect(
      error.toString(),
      'FixtureMissingError: $_capabilityAsset (not a JSON object)',
    );
  });

  test('a missing fixture names the asset', () async {
    final store = FixtureStore(bundle: MemoryAssetBundle({}));

    final error = await _thrown(() => store.capability('steps'));

    expect(error, isA<FixtureMissingError>());
    expect(
      error.toString(),
      'FixtureMissingError: $_capabilityAsset (not bundled)',
    );
  });

  test('capabilityFixture loads a capability asset', () async {
    final service = ApiService(testServer())
      ..fixtures = FixtureStore(
        bundle: MemoryAssetBundle({_capabilityAsset: '{"available": false}'}),
      );

    final result = await service.capabilityFixture('steps');

    expect(result, {'available': false});
  });
}

Future<Object> _thrown(Future<Object?> Function() call) async {
  try {
    await call();
  } catch (error) {
    return error;
  }
  fail('expected the call to throw');
}
