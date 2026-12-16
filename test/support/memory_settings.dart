import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

import 'package:heliolytics/app/data/services/storage/settings_store.dart';

/// The empty [SettingsStore] every test starts with, for code under test that
/// only needs somewhere to keep settings. `flutter_test_config.dart` opens a
/// fresh one before each test.
late SettingsStore testSettings;

/// A [SettingsStore] over the shared_preferences package's in-memory store,
/// holding [initial] as if an earlier run had saved it.
///
/// Each call starts a fresh in-memory store. To model an app restart, call
/// [SettingsStore.open] again without this helper: it reads what the first
/// store wrote.
Future<SettingsStore> openMemorySettings([
  Map<String, Object> initial = const {},
]) {
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.withData(initial);
  return SettingsStore.open();
}

/// The package's in-memory store plus a log of what reaches it, for tests that
/// check the order of writes or make a write fail.
///
/// Each write adds `write:<key>` to [log] and each removal `delete:<key>`. A
/// write throws, and is not logged, while [failWrites] is true or its key is
/// in [failKeys]. Open the store with
/// [openRecordingSettings].
base class RecordingSettingsPlatform extends InMemorySharedPreferencesAsync {
  RecordingSettingsPlatform() : super.empty();

  final List<String> log = [];
  bool failWrites = false;
  final Set<String> failKeys = {};

  Future<bool> _record(String key, Future<bool> Function() write) {
    if (failWrites || failKeys.contains(key)) {
      throw StateError('store unavailable');
    }
    log.add('write:$key');
    return write();
  }

  @override
  Future<bool> setBool(String key, bool value, SharedPreferencesOptions o) =>
      _record(key, () => super.setBool(key, value, o));

  @override
  Future<bool> setInt(String key, int value, SharedPreferencesOptions o) =>
      _record(key, () => super.setInt(key, value, o));

  @override
  Future<bool> setString(
    String key,
    String value,
    SharedPreferencesOptions o,
  ) => _record(key, () => super.setString(key, value, o));

  @override
  Future<bool> clear(
    ClearPreferencesParameters parameters,
    SharedPreferencesOptions options,
  ) {
    for (final key in parameters.filter.allowList ?? const <String>{}) {
      log.add('delete:$key');
    }
    return super.clear(parameters, options);
  }
}

/// A [SettingsStore] over [platform], which records its writes.
Future<SettingsStore> openRecordingSettings(
  RecordingSettingsPlatform platform,
) {
  SharedPreferencesAsyncPlatform.instance = platform;
  return SettingsStore.open();
}
