import 'package:heliolytics/app/data/services/storage/settings_store.dart';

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

  DateTime? get lastSyncDone => _read(lastSyncDoneKey);

  DateTime? get failingSince => _read(failingSinceKey);

  /// A full success: [at] becomes the last sync and the failing time clears.
  Future<void> saveSyncDone(DateTime at) => Future.wait([
    _store.set(lastSyncDoneKey, at.toUtc().toIso8601String()),
    _store.remove(failingSinceKey),
  ]);

  Future<void> saveFailingSince(DateTime at) =>
      _store.set(failingSinceKey, at.toUtc().toIso8601String());

  DateTime? _read(String key) {
    final raw = _store.getString(key);
    return raw == null ? null : DateTime.tryParse(raw)?.toUtc();
  }
}
