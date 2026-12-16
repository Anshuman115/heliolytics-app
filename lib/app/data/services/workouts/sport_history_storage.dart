import 'dart:convert';


import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';

const String sportHistoryStorageKey = 'heliolytics.sport_history';

/// The last copy of the recent workouts, kept so the sport chooser can show
/// its lists while the phone is offline. An unreadable copy reads as null.
class SportHistoryStorage {
  SportHistoryStorage(this._store);

  final SettingsStore _store;

  Future<List<ActivityMetric>?> read() async {
    final raw = _store.getString(sportHistoryStorageKey);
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

  Future<void> save(List<ActivityMetric> rows) => _store.set(
    sportHistoryStorageKey,
    jsonEncode([for (final row in rows) row.toJson()]),
  );
}
