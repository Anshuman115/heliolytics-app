import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/storage/settings_store.dart';

/// The newest badge time the owner has already seen: one UTC instant kept on
/// the phone.
///
/// The badge page compares each earned badge's time with it, so a badge earned
/// after it shows as just earned once. A stored value that cannot be parsed is
/// treated as no value at all.
class BadgeSeenStorage extends GetxService {
  BadgeSeenStorage(this._store);

  final SettingsStore _store;

  static const String storageKey = 'badges_last_seen';

  /// The stored instant in UTC, or null when there is none.
  Future<DateTime?> read() async {
    final raw = _store.getString(storageKey);
    if (raw == null) return null;
    return DateTime.tryParse(raw)?.toUtc();
  }

  /// Keeps [at] as the newest seen badge time.
  Future<void> save(DateTime at) =>
      _store.set(storageKey, at.toUtc().toIso8601String());
}
