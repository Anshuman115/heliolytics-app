import 'dart:convert';

import 'package:heliolytics/data/services/storage/settings_store.dart';

/// The two whole-sync clocks, kept on the phone.
///
/// `strap_last_sync_done` moves only when a run fetched and uploaded
/// everything it should. `strap_sync_failing_since` is set at the first
/// failed run and kept through repeated failures until the next full success.
/// A history cursor is never one of these times.
class SyncClocksStorage {
  SyncClocksStorage(this._store);

  final SettingsStore _store;

  static const String lastSyncDoneKey = 'strap_last_sync_done';
  static const String failingSinceKey = 'strap_sync_failing_since';
  static const String workoutRelinkDoneKey = 'strap_workout_relink_done';
  static const String readinessConfirmedKey = 'strap_readiness_confirmed';

  DateTime? get lastSyncDone => _read(lastSyncDoneKey);

  DateTime? get failingSince => _read(failingSinceKey);

  /// True once one upload linked every workout detail page it could. Until
  /// then the workout pair is read from history START (the server's marks were
  /// set before detail pages carried a workout id).
  bool get workoutRelinkDone => _store.getString(workoutRelinkDoneKey) != null;

  Future<void> saveWorkoutRelinkDone(DateTime at) =>
      _store.set(workoutRelinkDoneKey, at.toUtc().toIso8601String());

  /// A full success: [at] becomes the last sync and the failing time clears.
  Future<void> saveSyncDone(DateTime at) => Future.wait([
    _store.set(lastSyncDoneKey, at.toUtc().toIso8601String()),
    _store.remove(failingSinceKey),
  ]);

  Future<void> saveFailingSince(DateTime at) =>
      _store.set(failingSinceKey, at.toUtc().toIso8601String());

  /// Digest per part of the last readiness reply the server confirmed; empty
  /// when what is kept belongs to another [scope] (server account and strap).
  Map<String, String> readinessConfirmed(String scope) {
    final saved = _readiness();
    return saved != null && saved.scope == scope ? saved.parts : const {};
  }

  Future<void> saveReadinessConfirmed(
    String scope,
    Map<String, String> digests,
  ) => _saveReadiness(scope, {...readinessConfirmed(scope), ...digests});

  /// Forgets [parts], which the server no longer holds.
  Future<void> forgetReadinessConfirmed(Iterable<String> parts) async {
    final saved = _readiness();
    if (saved == null || !parts.any(saved.parts.containsKey)) return;
    await _saveReadiness(saved.scope, {
      for (final entry in saved.parts.entries)
        if (!parts.contains(entry.key)) entry.key: entry.value,
    });
  }

  Future<void> _saveReadiness(String scope, Map<String, String> parts) => _store
      .set(readinessConfirmedKey, jsonEncode({'scope': scope, 'parts': parts}));

  ({String scope, Map<String, String> parts})? _readiness() {
    final raw = _store.getString(readinessConfirmedKey);
    if (raw == null) return null;
    final json = jsonDecode(raw) as Map<String, dynamic>;
    return (
      scope: json['scope'] as String,
      parts: (json['parts'] as Map<String, dynamic>).cast<String, String>(),
    );
  }

  /// Removes both clocks and the confirmed readiness replies (Forget). The
  /// workout relink mark stays: it records a one-off repair of this phone's
  /// uploads, not anything about the strap.
  Future<void> clear() => Future.wait([
    _store.remove(lastSyncDoneKey),
    _store.remove(failingSinceKey),
    _store.remove(readinessConfirmedKey),
  ]);

  DateTime? _read(String key) {
    final raw = _store.getString(key);
    return raw == null ? null : DateTime.tryParse(raw)?.toUtc();
  }
}
