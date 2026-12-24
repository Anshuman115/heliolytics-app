import 'dart:typed_data';

import 'package:heliolytics/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_validator.dart';

const String authKeyStorageKey = 'heliolytics.auth_key';
const String strapMacStorageKey = 'heliolytics.strap_mac';
const String strapNameStorageKey = 'heliolytics.strap_name';
const String strapSetupPendingStorageKey = 'heliolytics.strap_setup_pending';
const String strapBatteryStorageKey = 'heliolytics.strap_battery';
const String strapLastFetchStorageKey = 'heliolytics.strap_last_fetch';
const String strapConnectHoldStorageKey = 'heliolytics.strap_connect_hold';
const String strapKeyRejectedStorageKey = 'heliolytics.strap_key_rejected';

/// What this phone knows about its strap. The auth key and the strap address
/// are secrets and live in the secure store; the name, the battery, the last
/// fetch time and the pending setup flag live in the settings store.
class AuthKeyStorage {
  AuthKeyStorage({required AuthKeyStore store, required SettingsStore settings})
    : _store = store,
      _settings = settings;

  final AuthKeyStore _store;
  final SettingsStore _settings;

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
      _settings.set(strapNameStorageKey, name.trim());

  Future<String?> readName() async => _settings.getString(strapNameStorageKey);

  Future<bool> hasMac() async => (await readMac()) != null;

  /// Removes the key, address, name and any pending setup from this phone.
  /// Health data stays; [clearReadings] removes the battery and fetch time.
  Future<void> forget() async {
    await _store.delete(authKeyStorageKey);
    await _store.delete(strapMacStorageKey);
    await _settings.remove(strapNameStorageKey);
    await _settings.remove(strapSetupPendingStorageKey);
  }

  /// Removes the last battery and the last fetch time (Forget).
  Future<void> clearReadings() => Future.wait([
    _settings.remove(strapBatteryStorageKey),
    _settings.remove(strapLastFetchStorageKey),
  ]);

  Future<void> saveConnectHold(bool held) =>
      _settings.set(strapConnectHoldStorageKey, held ? true : null);

  /// The owner disconnected the strap.
  bool get ownerHold => _settings.getBool(strapConnectHoldStorageKey) ?? false;

  Future<void> saveKeyRejected(bool rejected) =>
      _settings.set(strapKeyRejectedStorageKey, rejected ? true : null);

  /// The owner's disconnect or a rejected key.
  Future<bool> isConnectHeld() async =>
      ownerHold || (_settings.getBool(strapKeyRejectedStorageKey) ?? false);

  Future<void> markSetupPending() =>
      _settings.set(strapSetupPendingStorageKey, true);

  Future<bool> isSetupPending() async =>
      _settings.getBool(strapSetupPendingStorageKey) ?? false;

  Future<void> completeSetup() => _settings.remove(strapSetupPendingStorageKey);

  /// Strap battery — persisted after each successful BLE sync so the UI
  /// can display it even when not currently connected.
  Future<void> saveBattery(int percent) =>
      _settings.set(strapBatteryStorageKey, percent);

  Future<int?> readBattery() async => _settings.getInt(strapBatteryStorageKey);

  /// When the last strap fetch finished; the auto-sync cooldown reads it.
  Future<void> saveLastFetchAt(DateTime at) =>
      _settings.set(strapLastFetchStorageKey, at.toUtc().toIso8601String());

  Future<DateTime?> readLastFetchAt() async {
    final s = _settings.getString(strapLastFetchStorageKey);
    return s == null ? null : DateTime.tryParse(s);
  }
}
