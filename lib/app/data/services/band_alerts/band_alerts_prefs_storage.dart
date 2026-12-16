import 'dart:convert';

import 'package:heliolytics/app/data/models/band_alerts_config.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';

const String bandAlertsEnabledKey = 'band_alerts_enabled';
const String bandAlertsForwardCallsKey = 'band_alerts_forward_calls';
const String bandAlertsCallsOnlyKey = 'band_alerts_calls_only';
const String bandAlertsAllowlistKey = 'band_alerts_allowlist';

class BandAlertsPrefsStorage {
  final SettingsStore _store;
  BandAlertsPrefsStorage(this._store);

  Future<BandAlertsConfig> load() async {
    return BandAlertsConfig(
      enabled: _store.getBool(bandAlertsEnabledKey) ?? false,
      forwardCalls: _store.getBool(bandAlertsForwardCallsKey) ?? true,
      callsOnly: _store.getBool(bandAlertsCallsOnlyKey) ?? false,
      allowedPackages: _decodeAllowlist(
        _store.getString(bandAlertsAllowlistKey),
      ),
    );
  }

  Future<void> save(BandAlertsConfig config) async {
    await _store.set(bandAlertsEnabledKey, config.enabled);
    await _store.set(bandAlertsForwardCallsKey, config.forwardCalls);
    await _store.set(bandAlertsCallsOnlyKey, config.callsOnly);
    await _store.set(
      bandAlertsAllowlistKey,
      jsonEncode(config.allowedPackages.toList()..sort()),
    );
  }

  Set<String> _decodeAllowlist(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list.map((e) => e as String).toSet();
    } catch (e) {
      AppLogger.instance.log(
        'allowlist unreadable, using none: $e',
        tag: 'band_alerts_prefs',
      );
      return {};
    }
  }
}
