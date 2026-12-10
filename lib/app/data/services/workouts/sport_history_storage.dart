import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const String sportHistoryStorageKey = 'heliolytics.sport_history';

/// The last copy of the recent workouts, kept so the sport chooser can show
/// its lists while the phone is offline. An unreadable copy reads as null.
class SportHistoryStorage {
  SportHistoryStorage(this._store);

  final AuthKeyStore _store;

  Future<List<ActivityMetric>?> read() async {
    final raw = await _store.read(sportHistoryStorageKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final rows = jsonDecode(raw) as List;
      return rows
          .map(
            (e) => ActivityMetric.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> save(List<ActivityMetric> rows) => _store.write(
    sportHistoryStorageKey,
    jsonEncode([for (final row in rows) row.toJson()]),
  );
}

final sportHistoryStorageProvider = Provider<SportHistoryStorage>((ref) {
  return SportHistoryStorage(ref.watch(authKeyStoreProvider));
});
