import 'dart:convert';

import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

/// The last Ready setup for each sport, kept so the screen opens on the
/// values the user left there. An unreadable copy reads as null.
class WorkoutSetupStorage {
  WorkoutSetupStorage(this._store);

  final AuthKeyStore _store;

  static String keyFor(String sportId) => 'heliolytics.workout_setup.$sportId';

  Future<WorkoutSetup?> read(String sportId) async {
    final raw = await _store.read(keyFor(sportId));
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
      _store.write(keyFor(sportId), jsonEncode(setup.toJson()));
}
