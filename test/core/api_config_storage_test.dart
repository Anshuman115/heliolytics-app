import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/secure_store/auth_key_store.dart';
import 'package:heliolytics/api/config/api_config.dart';
import 'package:heliolytics/api/config/api_config_storage.dart';
import 'package:heliolytics/api/api_key.dart';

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

  test('a stored malformed key is not configured', () async {
    final store = _MemoryStore()
      ..values['api_base_url'] = 'https://api.example.com'
      ..values['api_key'] = 'web.$_secret';

    expect(await ApiConfigStorage(store).isConfigured(), isFalse);
  });

  test('clear removes the origin and the key', () async {
    final store = _MemoryStore();
    final config = ApiConfigStorage(store);
    await config.save(ApiConfig.parse('https://api.example.com', _key));

    await config.clear();

    expect(store.values, isEmpty);
    expect(await config.isConfigured(), isFalse);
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
