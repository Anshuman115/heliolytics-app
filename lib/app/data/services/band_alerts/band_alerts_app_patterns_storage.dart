import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/models/vibration_pattern.dart';

const String bandAlertsAppPatternsKey = 'band_alerts_app_patterns';

class BandAlertsAppPatternsStorage {
  final AuthKeyStore _store;
  BandAlertsAppPatternsStorage(this._store);

  /// Entries that are not valid patterns are skipped.
  Future<Map<String, VibrationPattern>> load() async {
    final raw = await _store.read(bandAlertsAppPatternsKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      final out = <String, VibrationPattern>{};
      for (final entry in decoded.entries) {
        final key = entry.key;
        if (key is! String) continue;
        final pattern = VibrationPattern.tryFromJson(entry.value);
        if (pattern != null) out[key] = pattern;
      }
      return out;
    } on FormatException catch (e) {
      AppLogger.instance.log(
        'app patterns unreadable, using defaults: $e',
        tag: 'band_alerts_patterns',
      );
      return {};
    }
  }

  Future<void> save(Map<String, VibrationPattern> patterns) async {
    final keys = patterns.keys.toList()..sort();
    final out = {for (final k in keys) k: patterns[k]!.onOffMs};
    await _store.write(bandAlertsAppPatternsKey, jsonEncode(out));
  }
}

final bandAlertsAppPatternsStorageProvider =
    Provider<BandAlertsAppPatternsStorage>((ref) {
  return BandAlertsAppPatternsStorage(ref.watch(authKeyStoreProvider));
});
