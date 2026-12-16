import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/app/data/models/api_key.dart';
import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/core/build_config.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const String apiBaseUrlStorageKey = 'api_base_url';
const String apiKeyStorageKey = 'api_key';

/// Cloud API origin and phone API key, both kept in secure storage.
class ApiConfigStorage {
  ApiConfigStorage(this._store);

  final AuthKeyStore _store;

  final StreamController<void> _changes = StreamController<void>.broadcast();

  /// Fires after [save] writes a new URL and key, so pages that read the
  /// config once can read it again.
  Stream<void> get changes => _changes.stream;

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
    _changes.add(null);
  }

  /// Build-time values ([seed] and [keySeed]) replace stored values when
  /// non-empty. Empty build values leave the stored values unchanged.
  Future<void> ensureDevDefaults({
    String seed = defaultApiUrl,
    String keySeed = defaultApiKey,
  }) async {
    if (keySeed.isNotEmpty && await read(apiKeyStorageKey) != keySeed) {
      await _store.write(apiKeyStorageKey, keySeed);
    }
    if (seed.isNotEmpty && await read(apiBaseUrlStorageKey) != seed) {
      await _store.write(apiBaseUrlStorageKey, seed);
    }
  }
}

final apiConfigStorageProvider = Provider<ApiConfigStorage>((ref) {
  return ApiConfigStorage(ref.watch(authKeyStoreProvider));
});

final apiConfiguredProvider = FutureProvider<bool>((ref) async {
  return ref.watch(apiConfigStorageProvider).isConfigured();
});
