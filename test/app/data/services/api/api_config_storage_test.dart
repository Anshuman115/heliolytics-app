import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/models/api_key.dart';

const _secret =
    '000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';
const _key = 'phone.$_secret';

void main() {
  test('stores a phone key and reports the API as configured', () async {
    final store = _MemoryStore();
    final config = ApiConfigStorage(store);

    await config.save(ApiConfig.parse('https://api.example.com', _key));

    expect(await config.read(apiKeyStorageKey), _key);
    expect(await config.read(apiBaseUrlStorageKey), 'https://api.example.com');
    expect(await config.isConfigured(), isTrue);
    expect(store.values['api_key'], _key);
  });

  test('changes emits once after a save', () async {
    final config = ApiConfigStorage(_MemoryStore());
    final emitted = <void>[];
    final subscription = config.changes.listen(emitted.add);
    addTearDown(subscription.cancel);

    await config.save(ApiConfig.parse('https://api.example.com', _key));
    await pumpEventQueue();

    expect(emitted, hasLength(1));
  });

  test('rejects web, unknown and malformed keys', () {
    for (final bad in [
      'web.$_secret',
      'phone.${_secret.toUpperCase()}',
      'phone.abc',
      'secret-only',
    ]) {
      expect(
        () => ApiConfig.parse('https://api.example.com', bad),
        throwsA(isA<ApiKeyFormatException>()),
        reason: bad,
      );
    }
  });

  group('build-time origin', () {
    const oldSeed = 'https://old.trycloudflare.com';
    const newSeed = 'https://new.trycloudflare.com';

    test('is written when nothing is stored', () async {
      final store = _MemoryStore();

      await ApiConfigStorage(store).ensureDevDefaults(seed: newSeed);

      expect(store.values['api_base_url'], newSeed);
    });

    test('replaces the origin an earlier build seeded', () async {
      final store = _MemoryStore();
      final config = ApiConfigStorage(store);
      await config.ensureDevDefaults(seed: oldSeed, debug: false);

      await config.ensureDevDefaults(seed: newSeed, debug: false);

      expect(store.values['api_base_url'], newSeed);
    });

    test('keeps an origin the user typed', () async {
      final store = _MemoryStore();
      final config = ApiConfigStorage(store);
      await config.ensureDevDefaults(seed: oldSeed);
      await config.save(ApiConfig.parse('https://mine.example.com', _key));

      await config.ensureDevDefaults(seed: newSeed);

      expect(store.values['api_base_url'], 'https://mine.example.com');
    });

    test('an install from before the seed was recorded: debug takes the new '
        'seed, release keeps the stored origin', () async {
      final debugStore = _MemoryStore()..values['api_base_url'] = oldSeed;
      final releaseStore = _MemoryStore()..values['api_base_url'] = oldSeed;

      await ApiConfigStorage(debugStore).ensureDevDefaults(seed: newSeed);
      await ApiConfigStorage(
        releaseStore,
      ).ensureDevDefaults(seed: newSeed, debug: false);

      expect(debugStore.values['api_base_url'], newSeed);
      expect(releaseStore.values['api_base_url'], oldSeed);
    });
  });

  group('build-time phone key', () {
    test('is written when no key is stored, and the API is configured',
        () async {
      final store = _MemoryStore();
      final config = ApiConfigStorage(store);

      await config.ensureDevDefaults(
        seed: 'https://new.trycloudflare.com',
        keySeed: _key,
      );

      expect(store.values['api_key'], _key);
      expect(await config.isConfigured(), isTrue);
    });

    const rotated =
        'phone.ffeeddccbbaa99887766554433221100ffeeddccbbaa99887766554433221100';

    test('replaces the key an earlier build seeded', () async {
      final store = _MemoryStore();
      final config = ApiConfigStorage(store);

      await config.ensureDevDefaults(keySeed: _key);
      await config.ensureDevDefaults(keySeed: rotated);

      expect(store.values['api_key'], rotated);
    });

    test('keeps a key typed in Settings', () async {
      final store = _MemoryStore();
      final config = ApiConfigStorage(store);
      await config.ensureDevDefaults(keySeed: _key);
      await config.save(ApiConfig.parse('https://api.example.com', rotated));

      await config.ensureDevDefaults(
        keySeed:
            'phone.0102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f',
      );

      expect(store.values['api_key'], rotated);
    });
  });

  test('a stored malformed key is not configured', () async {
    final store = _MemoryStore()
      ..values['api_base_url'] = 'https://api.example.com'
      ..values['api_key'] = 'web.$_secret';

    expect(await ApiConfigStorage(store).isConfigured(), isFalse);
  });
}

class _MemoryStore implements AuthKeyStore {
  final Map<String, String> values = {};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}
