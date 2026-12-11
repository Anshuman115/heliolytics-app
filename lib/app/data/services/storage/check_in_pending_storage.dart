import 'dart:convert';

import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

/// The check-in answer the phone still owes the server: one score per day.
///
/// The card stores the score here when the phone cannot reach the server and
/// sends it when the connection returns. A stored answer for a day other than
/// the one asked for is ignored, so a missed day never shows as today.
class CheckInPendingStorage extends GetxService {
  CheckInPendingStorage(this._store);

  final AuthKeyStore _store;

  static const String storageKey = 'check_in_pending';

  /// Reads the stored answer, dropping an entry that cannot be parsed.
  Future<CheckInPendingStorage> init() async {
    final pending = await read();
    if (pending == null && await _store.read(storageKey) != null) {
      await clear();
    }
    return this;
  }

  /// The stored answer, or null when there is none.
  Future<({String dayKey, int score})?> read() async {
    final raw = await _store.read(storageKey);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw);
      if (json is! Map) return null;
      final dayKey = json['dayKey'];
      final score = json['score'];
      if (dayKey is! String || score is! int) return null;
      return (dayKey: dayKey, score: score);
    } on FormatException {
      return null;
    }
  }

  /// Keeps [score] as the answer owed for [dayKey].
  Future<void> save(String dayKey, int score) => _store.write(
    storageKey,
    jsonEncode({'dayKey': dayKey, 'score': score}),
  );

  Future<void> clear() => _store.delete(storageKey);
}
