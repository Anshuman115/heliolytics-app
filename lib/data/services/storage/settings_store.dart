import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app's key-value store for settings that are not secret: the choices
/// the owner makes on the phone and the copies it keeps for offline use.
/// Secrets stay in the secure `AuthKeyStore`.
///
/// It wraps [SharedPreferencesWithCache], not `SharedPreferencesAsync`: the
/// whole store loads once in [open], then every read is synchronous, so
/// startup needs no further awaits. Only this app writes these keys, so the
/// cache cannot go stale.
class SettingsStore {
  SettingsStore(this._prefs);

  final SharedPreferencesWithCache _prefs;

  /// Loads every stored setting into memory.
  static Future<SettingsStore> open() async => SettingsStore(
    await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(),
    ),
  );

  bool? getBool(String key) => _prefs.getBool(key);

  int? getInt(String key) => _prefs.getInt(key);

  String? getString(String key) => _prefs.getString(key);

  /// Stores a [bool], [int] or [String] under [key]; null removes the key.
  Future<void> set(String key, Object? value) => switch (value) {
    null => _prefs.remove(key),
    final bool v => _prefs.setBool(key, v),
    final int v => _prefs.setInt(key, v),
    final String v => _prefs.setString(key, v),
    _ => throw ArgumentError.value(value, 'value', 'not a stored type'),
  };

  Future<void> remove(String key) => _prefs.remove(key);

  /// Stores [value] under [key], then publishes it on [rx]. A failed write
  /// leaves [rx] as it was.
  Future<void> setRx<T>(Rx<T> rx, String key, T value) async {
    await set(key, value);
    rx.value = value;
  }
}
