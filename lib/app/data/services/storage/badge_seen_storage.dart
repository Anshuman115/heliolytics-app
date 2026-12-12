import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

/// The newest badge time the owner has already seen: one UTC instant kept on
/// the phone.
///
/// The badge page compares each earned badge's time with it, so a badge earned
/// after it shows as just earned once. A stored value that cannot be parsed is
/// treated as no value at all.
class BadgeSeenStorage extends GetxService {
  BadgeSeenStorage(this._store);

  final AuthKeyStore _store;

  static const String storageKey = 'badges_last_seen';

  /// Reads the stored instant, dropping an entry that cannot be parsed.
  Future<BadgeSeenStorage> init() async {
    final seen = await read();
    if (seen == null && await _store.read(storageKey) != null) {
      await _store.delete(storageKey);
    }
    return this;
  }

  /// The stored instant in UTC, or null when there is none.
  Future<DateTime?> read() async {
    final raw = await _store.read(storageKey);
    if (raw == null) return null;
    return DateTime.tryParse(raw)?.toUtc();
  }

  /// Keeps [at] as the newest seen badge time.
  Future<void> save(DateTime at) =>
      _store.write(storageKey, at.toUtc().toIso8601String());
}
