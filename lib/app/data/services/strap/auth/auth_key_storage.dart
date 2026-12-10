import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_validator.dart';

const String authKeyStorageKey = 'heliolytics.auth_key';
const String strapMacStorageKey = 'heliolytics.strap_mac';
const String strapNameStorageKey = 'heliolytics.strap_name';
const String strapSetupPendingStorageKey = 'heliolytics.strap_setup_pending';
const String strapBatteryStorageKey = 'heliolytics.strap_battery';
const String strapLastFetchStorageKey = 'heliolytics.strap_last_fetch';
const String strapFirstSyncDaysStorageKey = 'heliolytics.strap_first_sync_days';

final authKeyStorageProvider = Provider<AuthKeyStorage>(
  (ref) => AuthKeyStorage(store: ref.watch(authKeyStoreProvider)),
);

class AuthKeyStorage {
  final AuthKeyStore _store;
  AuthKeyStorage({required AuthKeyStore store}) : _store = store;

  Future<void> save(String key) async {
    final reason = AuthKeyValidator.validate(key);
    if (reason != null) throw FormatException('Invalid auth key: $reason');
    await _store.write(authKeyStorageKey, AuthKeyValidator.normalize(key));
  }

  Future<String?> read() => _store.read(authKeyStorageKey);

  Future<Uint8List?> readBytes() async {
    final s = await read();
    return s == null ? null : AuthKeyValidator.toBytes(s);
  }

  Future<bool> hasKey() async => (await read()) != null;

  /// MAC address of the strap — stored so we can connect directly without scanning.
  Future<void> saveMac(String mac) =>
      _store.write(strapMacStorageKey, mac.toUpperCase().trim());

  Future<String?> readMac() => _store.read(strapMacStorageKey);

  /// The name the strap advertised when it was picked during setup.
  Future<void> saveName(String name) =>
      _store.write(strapNameStorageKey, name.trim());

  Future<String?> readName() => _store.read(strapNameStorageKey);

  Future<bool> hasMac() async => (await readMac()) != null;

  Future<void> markSetupPending() =>
      _store.write(strapSetupPendingStorageKey, '1');

  Future<bool> isSetupPending() async =>
      (await _store.read(strapSetupPendingStorageKey)) == '1';

  Future<void> completeSetup() => _store.delete(strapSetupPendingStorageKey);

  /// Strap battery — persisted after each successful BLE sync so the UI
  /// can display it even when not currently connected.
  Future<void> saveBattery(int percent) =>
      _store.write(strapBatteryStorageKey, '$percent');

  Future<int?> readBattery() async {
    final s = await _store.read(strapBatteryStorageKey);
    return s == null ? null : int.tryParse(s);
  }

  /// When the last strap fetch finished; the auto-sync cooldown reads it.
  Future<void> saveLastFetchAt(DateTime at) =>
      _store.write(strapLastFetchStorageKey, at.toUtc().toIso8601String());

  Future<DateTime?> readLastFetchAt() async {
    final s = await _store.read(strapLastFetchStorageKey);
    return s == null ? null : DateTime.tryParse(s);
  }

  /// The first-sync range the user picked in setup, kept until an upload is
  /// accepted so a retry uses the same range while the server is empty.
  Future<void> saveFirstSyncDays(int days) =>
      _store.write(strapFirstSyncDaysStorageKey, '$days');

  Future<int?> readFirstSyncDays() async {
    final s = await _store.read(strapFirstSyncDaysStorageKey);
    return s == null ? null : int.tryParse(s);
  }

  Future<void> clearFirstSyncDays() =>
      _store.delete(strapFirstSyncDaysStorageKey);
}
