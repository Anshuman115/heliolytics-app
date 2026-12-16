import 'dart:convert';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';
import 'package:heliolytics/app/data/models/vibration_pattern.dart';

const String bandAlertsCallPatternKey = 'band_alerts_call_pattern';

class BandAlertsCallPatternStorage {
  final SettingsStore _store;
  BandAlertsCallPatternStorage(this._store);

  Future<VibrationPattern> load() async {
    final fallback = VibrationSlot.incomingCall.defaultPattern;
    final raw = _store.getString(bandAlertsCallPatternKey);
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
      _store.set(bandAlertsCallPatternKey, jsonEncode(pattern.onOffMs));
}
