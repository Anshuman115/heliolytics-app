import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/api/api_key.dart';
import 'package:heliolytics/api/config/api_config.dart';
import 'package:heliolytics/core/build_config.dart';
import 'package:heliolytics/core/secure_store/auth_key_store.dart';

const String apiBaseUrlStorageKey = 'api_base_url';
const String apiKeyStorageKey = 'api_key';

/// Cloud API origin and phone API key, both kept in secure storage.
class ApiConfigStorage {
  ApiConfigStorage(this._store);

  final AuthKeyStore _store;

  /// The stored value for [key], or null when absent or empty.
  Future<String?> read(String key) async {
    final value = await _store.read(key);
    return (value == null || value.isEmpty) ? null : value;
  }

  Future<bool> isConfigured() async {
    final base = await read(apiBaseUrlStorageKey);
    final key = await read(apiKeyStorageKey);
    return base != null && key != null && ApiKey.validatePhone(key) == null;
  }

  Future<void> save(ApiConfig config) async {
    await _store.write(apiBaseUrlStorageKey, config.baseUrl);
    await _store.write(apiKeyStorageKey, config.apiKey);
  }

  Future<void> clear() async {
    await _store.delete(apiBaseUrlStorageKey);
    await _store.delete(apiKeyStorageKey);
  }

  /// Seeds the optional build-time origin when nothing is stored yet.
  Future<void> ensureDevDefaults() async {
    final url = await read(apiBaseUrlStorageKey);
    if (url == null && defaultApiUrl.isNotEmpty) {
      await _store.write(apiBaseUrlStorageKey, defaultApiUrl);
    }
  }
}

final apiConfigStorageProvider = Provider<ApiConfigStorage>((ref) {
  return ApiConfigStorage(ref.watch(authKeyStoreProvider));
});

final apiConfiguredProvider = FutureProvider<bool>((ref) async {
  return ref.watch(apiConfigStorageProvider).isConfigured();
});
