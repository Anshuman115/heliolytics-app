import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/app/data/models/api_key.dart';
import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/core/build_config.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const String apiBaseUrlStorageKey = 'api_base_url';
const String apiKeyStorageKey = 'api_key';

/// The build-time origin last written by [ApiConfigStorage.ensureDevDefaults].
const String apiBaseUrlSeedStorageKey = 'api_base_url_seed';

/// The build-time phone key last written by [ApiConfigStorage.ensureDevDefaults].
const String apiKeySeedStorageKey = 'api_key_seed';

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

  /// Seeds the optional build-time origin ([seed], from `API_URL`) and phone
  /// key ([keySeed], from `API_KEY`). The key is written when none is stored
  /// or when the stored key is the one an earlier build seeded, so a rotated
  /// key reaches the phone while a key typed in Settings always stays.
  ///
  /// It is written when no origin is stored, or when the stored origin is the
  /// one an earlier build seeded, so a new build with a new origin moves the
  /// app to it while an origin the user typed stays. Installs from before the
  /// seed was recorded cannot tell the two apart: a debug build takes the new
  /// seed, a release build keeps the stored origin.
  Future<void> ensureDevDefaults({
    String seed = defaultApiUrl,
    String keySeed = defaultApiKey,
    bool debug = kDebugMode,
  }) async {
    if (keySeed.isNotEmpty) {
      final key = await read(apiKeyStorageKey);
      final lastKeySeed = await read(apiKeySeedStorageKey);
      if ((key == null || key == lastKeySeed) && key != keySeed) {
        await _store.write(apiKeyStorageKey, keySeed);
      }
      if (lastKeySeed != keySeed) {
        await _store.write(apiKeySeedStorageKey, keySeed);
      }
    }
    if (seed.isEmpty) return;
    final url = await read(apiBaseUrlStorageKey);
    final lastSeed = await read(apiBaseUrlSeedStorageKey);
    final seeded =
        url == null || url == lastSeed || (lastSeed == null && debug);
    if (seeded && url != seed) {
      await _store.write(apiBaseUrlStorageKey, seed);
    }
    if (lastSeed != seed) await _store.write(apiBaseUrlSeedStorageKey, seed);
  }
}

final apiConfigStorageProvider = Provider<ApiConfigStorage>((ref) {
  return ApiConfigStorage(ref.watch(authKeyStoreProvider));
});

final apiConfiguredProvider = FutureProvider<bool>((ref) async {
  return ref.watch(apiConfigStorageProvider).isConfigured();
});
