import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/band_alerts/band_alerts_app_patterns_storage.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/strap/vibration/vibration_pattern.dart';

class BandAlertsAppPatternsNotifier
    extends Notifier<Map<String, VibrationPattern>> {
  void _log(String msg) =>
      AppLogger.instance.log(msg, tag: 'band_alerts_patterns');

  @override
  Map<String, VibrationPattern> build() {
    ref.keepAlive();
    _bootstrap();
    return const {};
  }

  Future<void> _bootstrap() async {
    final loaded = await ref.read(bandAlertsAppPatternsStorageProvider).load();
    state = Map<String, VibrationPattern>.unmodifiable(loaded);
  }

  VibrationPattern patternFor(String packageId) =>
      state[packageId] ?? VibrationSlot.appAlerts.defaultPattern;

  Future<void> setPattern(String packageId, VibrationPattern pattern) async {
    final next = {...state, packageId: pattern};
    await ref.read(bandAlertsAppPatternsStorageProvider).save(next);
    state = Map<String, VibrationPattern>.unmodifiable(next);
    _log('pattern saved $packageId (${pattern.onOffMs.length} items)');
  }
}

final bandAlertsAppPatternsProvider =
    NotifierProvider<
      BandAlertsAppPatternsNotifier,
      Map<String, VibrationPattern>
    >(BandAlertsAppPatternsNotifier.new);
