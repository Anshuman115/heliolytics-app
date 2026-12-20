import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';

const String workoutSessionBoxName = 'workout_session_box';

/// The workout the phone is recording and the ones it has not sent yet, kept
/// in a Hive box opened at startup in main.dart so they survive the app being
/// killed.
///
/// A workout is two kinds of entry, so a reading a second never rewrites the
/// whole session: one `meta` entry with everything but the heart-rate
/// readings, and `samples` entries that hold the readings in chunks of
/// [chunkSize]. An entry that fails to decode reads as missing, and a disk
/// failure never throws.
class WorkoutSessionStorage {
  WorkoutSessionStorage({Box<String>? box}) : _boxOverride = box;

  /// Readings in one `samples` entry; only the newest chunk is rewritten.
  static const int chunkSize = 300;

  static const String _activeKey = 'active';

  final Box<String>? _boxOverride;

  Box<String>? get _box {
    if (_boxOverride != null) return _boxOverride;
    if (!Hive.isBoxOpen(workoutSessionBoxName)) return null;
    return Hive.box<String>(workoutSessionBoxName);
  }

  static String _metaKey(String clientId) => 'meta:$clientId';

  static String _samplesPrefix(String clientId) => 'samples:$clientId:';

  static String _samplesKey(String clientId, int chunk) =>
      '${_samplesPrefix(clientId)}$chunk';

  /// The client id of the workout still running, or null.
  String? readActive() => _box?.get(_activeKey);

  Future<void> setActive(String? clientId) => _write(
    () async => clientId == null
        ? _box?.delete(_activeKey)
        : _box?.put(_activeKey, clientId),
  );

  /// Every client id with a stored workout.
  List<String> clientIds() {
    final box = _box;
    if (box == null) return const <String>[];
    const prefix = 'meta:';
    return [
      for (final key in box.keys)
        if (key is String && key.startsWith(prefix))
          key.substring(prefix.length),
    ];
  }

  Future<void> saveMeta(String clientId, Map<String, dynamic> meta) =>
      _write(() async => _box?.put(_metaKey(clientId), jsonEncode(meta)));

  Map<String, dynamic>? readMeta(String clientId) {
    final raw = _box?.get(_metaKey(clientId));
    if (raw == null) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }

  /// Stores [readings], the readings of chunk number [chunk].
  Future<void> saveSamples(
    String clientId,
    int chunk,
    List<Map<String, dynamic>> readings,
  ) => _write(
    () async => _box?.put(_samplesKey(clientId, chunk), jsonEncode(readings)),
  );

  /// Every stored reading of [clientId], oldest first.
  List<Map<String, dynamic>> readSamples(String clientId) {
    final box = _box;
    if (box == null) return const <Map<String, dynamic>>[];
    final readings = <Map<String, dynamic>>[];
    try {
      for (var chunk = 0; ; chunk++) {
        final raw = box.get(_samplesKey(clientId, chunk));
        if (raw == null) break;
        for (final reading in jsonDecode(raw) as List) {
          readings.add(Map<String, dynamic>.from(reading as Map));
        }
      }
    } catch (_) {
      return const <Map<String, dynamic>>[];
    }
    return readings;
  }

  /// Removes the workout [clientId], its readings included.
  Future<void> delete(String clientId) => _write(() async {
    final box = _box;
    if (box == null) return;
    await box.delete(_metaKey(clientId));
    final prefix = _samplesPrefix(clientId);
    final keys = [
      for (final key in box.keys)
        if (key is String && key.startsWith(prefix)) key,
    ];
    await box.deleteAll(keys);
    if (box.get(_activeKey) == clientId) await box.delete(_activeKey);
  });

  Future<void> _write(Future<void> Function() write) async {
    try {
      await write();
    } catch (_) {
      // Best effort: a disk failure must never crash a running workout.
    }
  }
}
