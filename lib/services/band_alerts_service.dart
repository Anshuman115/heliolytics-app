import 'dart:async';

import 'package:get/get.dart';
import 'package:heliolytics/band_alerts/band_alerts_app_patterns_storage.dart';
import 'package:heliolytics/band_alerts/band_alerts_call_pattern_storage.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/strap/vibration/vibration_pattern.dart';

/// Per-app vibration patterns for band alerts. Loads on the first [start],
/// [patternFor] or [setPattern], never on construction.
class BandAlertsAppPatterns {
  BandAlertsAppPatterns(this._storage);

  final BandAlertsAppPatternsStorage _storage;
  final Rx<Map<String, VibrationPattern>> patterns =
      Rx<Map<String, VibrationPattern>>(const <String, VibrationPattern>{});
  bool _started = false;

  void _log(String msg) =>
      AppLogger.instance.log(msg, tag: 'band_alerts_patterns');

  void start() {
    if (_started) return;
    _started = true;
    unawaited(_bootstrap());
  }

  Future<void> _bootstrap() async {
    final loaded = await _storage.load();
    patterns.value = Map<String, VibrationPattern>.unmodifiable(loaded);
  }

  VibrationPattern patternFor(String packageId) {
    start();
    return patterns.value[packageId] ?? VibrationSlot.appAlerts.defaultPattern;
  }

  Future<void> setPattern(String packageId, VibrationPattern pattern) async {
    start();
    final next = {...patterns.value, packageId: pattern};
    await _storage.save(next);
    patterns.value = Map<String, VibrationPattern>.unmodifiable(next);
    _log('pattern saved $packageId (${pattern.onOffMs.length} items)');
  }
}

/// The vibration pattern repeated for an incoming call. Loads on the first
/// [start], [current] or [setPattern], never on construction.
class BandAlertsCallPattern {
  BandAlertsCallPattern(this._storage);

  final BandAlertsCallPatternStorage _storage;
  final Rx<VibrationPattern> pattern = Rx<VibrationPattern>(
    VibrationSlot.incomingCall.defaultPattern,
  );
  bool _started = false;

  void _log(String msg) =>
      AppLogger.instance.log(msg, tag: 'band_alerts_call_pattern');

  void start() {
    if (_started) return;
    _started = true;
    unawaited(_bootstrap());
  }

  Future<void> _bootstrap() async {
    pattern.value = await _storage.load();
  }

  VibrationPattern get current {
    start();
    return pattern.value;
  }

  Future<void> setPattern(VibrationPattern value) async {
    start();
    await _storage.save(value);
    pattern.value = value;
    _log('call pattern saved (${value.onOffMs.length} items)');
  }
}
