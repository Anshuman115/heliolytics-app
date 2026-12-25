import 'dart:async';
import 'dart:convert';

import 'package:get/get.dart';

import 'package:heliolytics/data/services/storage/settings_store.dart';

/// The check-in answers the phone still owes the server: one score per day.
///
/// The card stores a score here before it tries the network and keeps it until
/// the server stores it or refuses it. Answers are keyed by day, so a missed
/// earlier day waits for its own send and is never replaced by today's answer.
class CheckInPendingStorage extends GetxService {
  CheckInPendingStorage(this._store);

  final SettingsStore _store;

  static const String storageKey = 'check_in_pending';

  final StreamController<String> _saved = StreamController<String>.broadcast();

  /// The days an answer was given for, whether or not the server has it yet.
  Stream<String> get saved => _saved.stream;

  @override
  void onClose() {
    unawaited(_saved.close());
    super.onClose();
  }

  bool get hasPending => _store.getString(storageKey) != null;

  /// Every stored answer by Asia/Kolkata day; empty when none is owed.
  Future<Map<String, int>> read() async => _readNow();

  /// Keeps [score] as the answer owed for [dayKey], replacing that day's only.
  Future<void> save(String dayKey, int score) async {
    final owed = _readNow()..[dayKey] = score;
    await _write(owed);
    _saved.add(dayKey);
  }

  /// Stops owing the answer for [dayKey].
  Future<void> clear(String dayKey) {
    final owed = _readNow();
    if (!owed.containsKey(dayKey)) return Future.value();
    owed.remove(dayKey);
    return _write(owed);
  }

  /// Reads the stored map. A build that kept one answer as
  /// `{"dayKey": …, "score": …}` stays readable, so upgrading does not drop
  /// the answer it waited to send.
  Map<String, int> _readNow() {
    final raw = _store.getString(storageKey);
    if (raw == null) return {};
    try {
      final json = jsonDecode(raw);
      if (json is! Map) return {};
      final dayKey = json['dayKey'];
      final score = json['score'];
      if (dayKey is String && score is int) return {dayKey: score};
      final owed = <String, int>{};
      json.forEach((key, value) {
        if (key is String && value is int) owed[key] = value;
      });
      return owed;
    } on FormatException {
      return {};
    }
  }

  Future<void> _write(Map<String, int> owed) => owed.isEmpty
      ? _store.remove(storageKey)
      : _store.set(storageKey, jsonEncode(owed));
}
