import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';

const String cachedDaysBoxName = 'cached_days_box';

/// One saved day: its bundle, when the phone saved it and whether something
/// since made the copy untrustworthy ([stale]).
class SavedDay {
  const SavedDay({required this.bundle, this.savedAt, this.stale = false});

  final DayBundle bundle;

  /// When the phone saved the bundle; null for an entry an older build wrote
  /// without a stamp.
  final DateTime? savedAt;

  /// True after an accepted upload or a profile change: the copy still serves
  /// as the offline fallback but a read of the server comes first.
  final bool stale;

  /// True when the copy may stand for the closed day [dayKey] without asking
  /// the server: it was saved after that IST day ended and nothing marked it
  /// stale since. A copy saved during the day is a mid-day snapshot.
  bool isFinalFor(String dayKey) {
    final at = savedAt;
    if (stale || at == null) return false;
    final closedAt = dayKeyToDate(
      dayKey,
    ).add(const Duration(days: 1, seconds: -istOffsetSec));
    return !at.toUtc().isBefore(closedAt);
  }
}

/// Per-day bundle cache in a Hive box opened at startup in main.dart. Each
/// entry is a JSON envelope around an encoded [DayBundle], keyed by dayKey, so
/// the box stays a plain `Box<String>`. An entry that fails to decode is a
/// cache miss.
class DailyBundleCacheStorage {
  DailyBundleCacheStorage({Box<String>? box}) : _boxOverride = box;

  /// The one non-day entry: the account the saved days belong to.
  static const String accountKey = '__account__';

  final Box<String>? _boxOverride;

  Box<String>? get _box {
    if (_boxOverride != null) return _boxOverride;
    if (!Hive.isBoxOpen(cachedDaysBoxName)) return null;
    return Hive.box<String>(cachedDaysBoxName);
  }

  /// Binds the box to [account], the API origin plus key fingerprint. A
  /// different account or server clears every saved day first, so a rebuilt
  /// app never shows the earlier account's data.
  Future<void> bindAccount(String account) async {
    final box = _box;
    if (box == null) return;
    try {
      if (box.get(accountKey) == account) return;
      await box.clear();
      await box.put(accountKey, account);
    } catch (_) {
      // A disk failure must not crash the page; the day then reads as a miss.
    }
  }

  Future<SavedDay?> read(String dayKey) async {
    final box = _box;
    if (box == null) return null;
    try {
      final raw = box.get(dayKey);
      if (raw == null) return null;
      return _decode(raw);
    } catch (_) {
      return null;
    }
  }

  /// Saves [bundle] as confirmed at [savedAt].
  Future<void> write(
    String dayKey,
    DayBundle bundle, {
    required DateTime savedAt,
  }) async {
    try {
      await _box?.put(
        dayKey,
        _encode(SavedDay(bundle: bundle, savedAt: savedAt)),
      );
    } catch (_) {
      // Best-effort — a disk failure must never crash the app.
    }
  }

  /// The newest day with a cached bundle, or null when nothing is cached.
  /// Day keys sort as dates, so the last key is the newest day.
  Future<String?> newestDayKey() async {
    final box = _box;
    if (box == null || box.isEmpty) return null;
    String? newest;
    for (final key in box.keys) {
      final day = key.toString();
      if (day == accountKey) continue;
      if (newest == null || day.compareTo(newest) > 0) newest = day;
    }
    return newest;
  }

  /// Marks every saved day stale. The server accepted an upload or the
  /// profile changed, so each closed day is read again first; the saved copy
  /// stays as the offline fallback, so a cold restart without a network still
  /// has the days.
  Future<void> markAllStale() async {
    final box = _box;
    if (box == null) return;
    for (final key in box.keys.toList()) {
      final day = key.toString();
      if (day == accountKey) continue;
      try {
        final raw = box.get(day);
        if (raw == null) continue;
        final saved = _decode(raw);
        if (saved.stale) continue;
        await box.put(
          day,
          _encode(
            SavedDay(bundle: saved.bundle, savedAt: saved.savedAt, stale: true),
          ),
        );
      } catch (_) {
        // An entry that cannot be read is already a miss.
      }
    }
  }

  /// Drops one saved day after a confirmed edit or deletion.
  Future<void> delete(String dayKey) async {
    await _box?.delete(dayKey);
  }

  static String _encode(SavedDay saved) => jsonEncode({
    'savedAt': saved.savedAt?.toUtc().toIso8601String(),
    'stale': saved.stale,
    'bundle': saved.bundle.toJson(),
  });

  /// An entry an older build wrote is the bare bundle: it has no stamp, so it
  /// is never trusted as a closed day.
  static SavedDay _decode(String raw) {
    final json = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    final bundle = json['bundle'];
    if (bundle is! Map) return SavedDay(bundle: DayBundle.fromJson(json));
    final at = json['savedAt'];
    return SavedDay(
      bundle: DayBundle.fromJson(Map<String, dynamic>.from(bundle)),
      savedAt: at is String ? DateTime.parse(at) : null,
      stale: json['stale'] == true,
    );
  }
}
