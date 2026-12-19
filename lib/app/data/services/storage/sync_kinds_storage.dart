import 'dart:convert';

import 'package:heliolytics/app/data/models/ingest_result.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/sync/sync_kinds.dart';

/// The last sync of every kind, kept on the phone so Sync details shows the
/// same rows after a restart.
///
/// Per kind it keeps the last good time and the outcome of the last run: done
/// with its rows or bytes, or failed with the reason. Nothing is kept as done
/// unless the run confirmed it: a kind whose bytes the server has not yet
/// answered for is stored as not reached, so a restart never draws it
/// complete. One JSON value holds all kinds; a value that cannot be read back
/// is treated as no value.
class SyncKindsStorage {
  SyncKindsStorage(this._store);

  final SettingsStore _store;

  static const String storageKey = 'sync_kinds_last';

  /// The stored snapshot, or null when none is stored or it cannot be read.
  Future<SyncKindsSnapshot?> load() async {
    final raw = _store.getString(storageKey);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, Object?>) return null;
      final entries = [
        for (final kind in SyncKind.values) _decode(kind, decoded[kind.name]),
      ];
      final hasRun = entries.any((e) => e.status != SyncKindStatus.waiting);
      if (!hasRun && entries.every(_blank)) return null;
      return SyncKindsSnapshot(entries, hasRun: hasRun);
    } on FormatException {
      return null;
    }
  }

  /// Keeps the confirmed state of every kind in [snapshot]; with nothing to
  /// keep, the stored value is removed.
  Future<void> save(SyncKindsSnapshot snapshot) {
    final kept = {
      for (final entry in snapshot.entries)
        if (_encode(entry) case final stored?) entry.kind.name: stored,
    };
    return kept.isEmpty
        ? _store.remove(storageKey)
        : _store.set(storageKey, jsonEncode(kept));
  }

  Future<void> clear() => _store.remove(storageKey);

  /// True when the entry holds no clock at all.
  static bool _blank(SyncKindEntry e) =>
      e.lastGoodAt == null &&
      e.lastCheckedAt == null &&
      e.newestSampleAt == null &&
      e.lastError == null;

  static String _iso(DateTime at) => at.toUtc().toIso8601String();

  static DateTime? _time(Object? raw) =>
      raw is String ? DateTime.tryParse(raw)?.toUtc() : null;

  /// A kind is done for good only when the server answered for its bytes (or
  /// it had none) and a good time is on record; a failed kind keeps its
  /// reason; every other state is kept as not reached.
  static Map<String, Object?>? _encode(SyncKindEntry e) {
    final confirmed =
        e.status == SyncKindStatus.done &&
        e.lastGoodAt != null &&
        (e.bytes == 0 || e.rows != null);
    final failed = e.status == SyncKindStatus.failed;
    if (!confirmed && !failed && _blank(e)) return null;
    return {
      'status': confirmed
          ? 'done'
          : failed
          ? 'failed'
          : 'waiting',
      if (e.lastGoodAt != null) 'lastGoodAt': _iso(e.lastGoodAt!),
      if (e.lastCheckedAt != null) 'lastCheckedAt': _iso(e.lastCheckedAt!),
      if (e.newestSampleAt != null) 'newestSampleAt': _iso(e.newestSampleAt!),
      if (e.lastError != null) 'lastError': e.lastError,
      if (e.lastErrorAt != null) 'lastErrorAt': _iso(e.lastErrorAt!),
      if (confirmed || failed) ...{
        if (e.fetchOutcome != null) 'fetchOutcome': e.fetchOutcome!.name,
        'bytes': e.bytes,
        if (e.rows != null) 'rows': e.rows,
        if (e.uploadStatus != null) 'upload': e.uploadStatus!.name,
        if (e.rejected) 'rejected': true,
      },
    };
  }

  static SyncKindEntry _decode(SyncKind kind, Object? raw) {
    if (raw is! Map<String, Object?>) return SyncKindEntry(kind: kind);
    final lastGoodAt = _time(raw['lastGoodAt']);
    final lastCheckedAt = _time(raw['lastCheckedAt']);
    final newestSampleAt = _time(raw['newestSampleAt']);
    final lastError = raw['lastError'] is String
        ? raw['lastError'] as String
        : null;
    final lastErrorAt = _time(raw['lastErrorAt']);
    final outcome = _named(TypeFetchOutcome.values, raw['fetchOutcome']);
    final upload = _named(IngestStatus.values, raw['upload']);
    final rejected = raw['rejected'] == true;
    final bytes = raw['bytes'] is int ? raw['bytes'] as int : 0;
    final rows = raw['rows'] is int ? raw['rows'] as int : null;
    final status = switch (raw['status']) {
      'done' when lastGoodAt != null && (bytes == 0 || rows != null) =>
        SyncKindStatus.done,
      'failed' when outcome != null || rejected => SyncKindStatus.failed,
      _ => SyncKindStatus.waiting,
    };
    if (status == SyncKindStatus.waiting) {
      return SyncKindEntry(
        kind: kind,
        lastGoodAt: lastGoodAt,
        lastCheckedAt: lastCheckedAt,
        newestSampleAt: newestSampleAt,
        lastError: lastError,
        lastErrorAt: lastErrorAt,
      );
    }
    return SyncKindEntry(
      kind: kind,
      status: status,
      fetchOutcome: outcome,
      bytes: bytes,
      rows: rows,
      uploadStatus: upload,
      rejected: rejected,
      lastGoodAt: lastGoodAt,
      lastCheckedAt: lastCheckedAt,
      newestSampleAt: newestSampleAt,
      lastError: lastError,
      lastErrorAt: lastErrorAt,
    );
  }

  static T? _named<T extends Enum>(List<T> values, Object? name) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    return null;
  }
}
