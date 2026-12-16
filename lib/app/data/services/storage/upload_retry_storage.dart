import 'dart:convert';

import 'package:heliolytics/app/data/services/storage/settings_store.dart';

/// When the saved upload may next be sent automatically, and how many
/// attempts in a row have failed.
class UploadRetryState {
  const UploadRetryState({
    required this.sessionId,
    this.attempts = 0,
    this.nextTryAt,
  });

  /// The upload this belongs to; a state for another session is ignored.
  final String sessionId;

  /// Failures in a row that set the backoff; 0 after a success.
  final int attempts;

  /// No automatic send before this time; null means no wait.
  final DateTime? nextTryAt;
}

/// Keeps the retry state of the saved upload across an app restart, so a
/// restart honours the wait the server or the backoff asked for. One JSON
/// value; a value that cannot be read back is treated as none.
class UploadRetryStorage {
  UploadRetryStorage(this._store);

  final SettingsStore _store;

  static const String storageKey = 'upload_retry_state';

  UploadRetryState? load() {
    final raw = _store.getString(storageKey);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw);
      if (json is! Map<String, Object?>) return null;
      final sessionId = json['sessionId'];
      if (sessionId is! String) return null;
      final next = json['nextTryAt'];
      return UploadRetryState(
        sessionId: sessionId,
        attempts: json['attempts'] is int ? json['attempts'] as int : 0,
        nextTryAt: next is String ? DateTime.tryParse(next)?.toUtc() : null,
      );
    } on FormatException {
      return null;
    }
  }

  Future<void> save(UploadRetryState state) => _store.set(
    storageKey,
    jsonEncode({
      'sessionId': state.sessionId,
      'attempts': state.attempts,
      if (state.nextTryAt != null)
        'nextTryAt': state.nextTryAt!.toUtc().toIso8601String(),
    }),
  );

  Future<void> clear() => _store.remove(storageKey);
}
