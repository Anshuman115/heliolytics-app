import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/secure_store/auth_key_store.dart';
import 'package:heliolytics/strap/vibration/vibration_pattern.dart';

const String bandAlertsCallPatternKey = 'band_alerts_call_pattern';

class BandAlertsCallPatternStorage {
  final AuthKeyStore _store;
  BandAlertsCallPatternStorage(this._store);

  /// The saved call pattern, or the default when none is saved or it is invalid.
  Future<VibrationPattern> load() async {
    final raw = await _store.read(bandAlertsCallPatternKey);
    if (raw == null || raw.isEmpty) return VibrationPattern.callDefault;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return VibrationPattern.callDefault;
      return VibrationPattern.tryFrom(decoded.whereType<int>()) ??
          VibrationPattern.callDefault;
    } on FormatException catch (e) {
      AppLogger.instance.log(
        'call pattern unreadable, using default: $e',
        tag: 'band_alerts_call_pattern',
      );
      return VibrationPattern.callDefault;
    }
  }

  Future<void> save(VibrationPattern pattern) =>
      _store.write(bandAlertsCallPatternKey, jsonEncode(pattern.onOffMs));
}

final bandAlertsCallPatternStorageProvider =
    Provider<BandAlertsCallPatternStorage>((ref) {
  return BandAlertsCallPatternStorage(ref.watch(authKeyStoreProvider));
});
