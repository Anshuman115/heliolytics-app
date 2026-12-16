import 'dart:convert';

import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';

/// The last Ready setup for each sport, kept so the screen opens on the
/// values the user left there. An unreadable copy reads as null.
class WorkoutSetupStorage {
  WorkoutSetupStorage(this._store);

  final SettingsStore _store;

  static const String keyPrefix = 'heliolytics.workout_setup.';

  static String keyFor(String sportId) => '$keyPrefix$sportId';

  Future<WorkoutSetup?> read(String sportId) async {
    final raw = _store.getString(keyFor(sportId));
    if (raw == null || raw.isEmpty) return null;
    try {
      return WorkoutSetup.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> save(String sportId, WorkoutSetup setup) =>
      _store.set(keyFor(sportId), jsonEncode(setup.toJson()));
}
