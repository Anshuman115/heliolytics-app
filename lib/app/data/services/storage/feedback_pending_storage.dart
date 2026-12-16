import 'dart:convert';

import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/feedback.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';

/// The feedback note the phone still owes the server: one note at a time.
///
/// Help stores the note here when the phone cannot reach the server and
/// sends it when the connection returns. A newer note replaces the stored
/// one, so a stale note never sends twice.
class FeedbackPendingStorage extends GetxService {
  FeedbackPendingStorage(this._store);

  final SettingsStore _store;

  static const String storageKey = 'feedback_pending';

  /// The stored note, or null when there is none or it cannot be parsed.
  Future<FeedbackNote?> read() async {
    final raw = _store.getString(storageKey);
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
      _store.set(storageKey, jsonEncode(note.toJson()));

  Future<void> clear() => _store.remove(storageKey);
}
