import 'dart:convert';

import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/feedback.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

/// The feedback note the phone still owes the server: one note at a time.
///
/// Help stores the note here when the phone cannot reach the server and
/// sends it when the connection returns. A newer note replaces the stored
/// one, so a stale note never sends twice.
class FeedbackPendingStorage extends GetxService {
  FeedbackPendingStorage(this._store);

  final AuthKeyStore _store;

  static const String storageKey = 'feedback_pending';

  /// Reads the stored note, dropping an entry that cannot be parsed.
  Future<FeedbackPendingStorage> init() async {
    final pending = await read();
    if (pending == null && await _store.read(storageKey) != null) {
      await clear();
    }
    return this;
  }

  /// The stored note, or null when there is none.
  Future<FeedbackNote?> read() async {
    final raw = await _store.read(storageKey);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw);
      if (json is! Map) return null;
      return FeedbackNote.fromJson(Map<String, dynamic>.from(json));
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  /// Keeps [note] as the note owed to the server.
  Future<void> save(FeedbackNote note) =>
      _store.write(storageKey, jsonEncode(note.toJson()));

  Future<void> clear() => _store.delete(storageKey);
}
