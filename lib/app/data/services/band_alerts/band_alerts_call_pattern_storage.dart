import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/models/vibration_pattern.dart';

const String bandAlertsCallPatternKey = 'band_alerts_call_pattern';

class BandAlertsCallPatternStorage {
  final AuthKeyStore _store;
  BandAlertsCallPatternStorage(this._store);

  Future<VibrationPattern> load() async {
    final fallback = VibrationSlot.incomingCall.defaultPattern;
    final raw = await _store.read(bandAlertsCallPatternKey);
    if (raw == null || raw.isEmpty) return fallback;
    try {
      final decoded = jsonDecode(raw);
      return VibrationPattern.tryFromJson(decoded) ?? fallback;
    } on FormatException catch (e) {
      AppLogger.instance.log(
        'call pattern unreadable, using default: $e',
        tag: 'band_alerts_call_pattern',
      );
      return fallback;
    }
  }

  Future<void> save(VibrationPattern pattern) =>
      _store.write(bandAlertsCallPatternKey, jsonEncode(pattern.onOffMs));
}

final bandAlertsCallPatternStorageProvider =
    Provider<BandAlertsCallPatternStorage>((ref) {
  return BandAlertsCallPatternStorage(ref.watch(authKeyStoreProvider));
});
