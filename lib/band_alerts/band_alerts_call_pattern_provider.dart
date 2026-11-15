import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/band_alerts/band_alerts_call_pattern_storage.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/strap/vibration/vibration_pattern.dart';

class BandAlertsCallPatternNotifier extends Notifier<VibrationPattern> {
  void _log(String msg) =>
      AppLogger.instance.log(msg, tag: 'band_alerts_call_pattern');

  @override
  VibrationPattern build() {
    ref.keepAlive();
    _bootstrap();
    return VibrationSlot.incomingCall.defaultPattern;
  }

  Future<void> _bootstrap() async {
    state = await ref.read(bandAlertsCallPatternStorageProvider).load();
  }

  Future<void> setPattern(VibrationPattern pattern) async {
    await ref.read(bandAlertsCallPatternStorageProvider).save(pattern);
    state = pattern;
    _log('call pattern saved (${pattern.onOffMs.length} items)');
  }
}

final bandAlertsCallPatternProvider =
    NotifierProvider<BandAlertsCallPatternNotifier, VibrationPattern>(
      BandAlertsCallPatternNotifier.new,
    );
