import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/services/api/read_requests.dart';

const String cachedDaysBoxName = 'cached_days_box';

/// Per-day bundle cache in a Hive box opened at startup in main.dart. Each
/// entry is a JSON-encoded [DayBundle] keyed by dayKey, so the box stays a
/// plain `Box<String>`. An entry that fails to decode is a cache miss.
class DailyBundleCacheStorage {
  DailyBundleCacheStorage({Box<String>? box}) : _boxOverride = box;

  /// The one non-day entry: the account the saved days belong to.
  static const String accountKey = '__account__';

  final Box<String>? _boxOverride;
  String? _account;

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
    _account = account;
    if (box == null) return;
    try {
      if (box.get(accountKey) == account) return;
      await box.clear();
      await box.put(accountKey, account);
      ReadRequests.instance.invalidate();
    } catch (_) {
      // A disk failure must not crash the page; the day then reads as a miss.
    }
  }

  Future<DayBundle?> read(String dayKey) async {
    final box = _box;
    if (box == null) return null;
    try {
      final raw = box.get(dayKey);
      if (raw == null) return null;
      return DayBundle.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> write(String dayKey, DayBundle bundle) async {
    try {
      await _box?.put(dayKey, jsonEncode(bundle.toJson()));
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

  /// Drops every saved day. The sync stack calls this after the server
  /// accepted an upload, so the first read that follows asks for the new data
  /// instead of joining a read that started before it.
  Future<void> clear() async {
    ReadRequests.instance.invalidate();
    final box = _box;
    final account = _account ?? box?.get(accountKey);
    await box?.clear();
    if (account != null) await box?.put(accountKey, account);
  }

  /// Drops one saved day after a confirmed edit or deletion.
  Future<void> delete(String dayKey) async {
    ReadRequests.instance.invalidate();
    await _box?.delete(dayKey);
  }
}
