import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/band_alerts/band_alerts_provider.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/app/data/models/vibration_pattern.dart';

/// Old screens' view of [BandAlertsCallPattern] until Riverpod is removed
/// (ticket 105).
class BandAlertsCallPatternNotifier extends Notifier<VibrationPattern> {
  late BandAlertsCallPattern _callPattern;

  @override
  VibrationPattern build() {
    ref.keepAlive();
    _callPattern = ref.read(bandAlertsServiceProvider).callPattern;
    final sub = _callPattern.pattern.listen((next) => state = next);
    ref.onDispose(sub.cancel);
    _callPattern.start();
    return _callPattern.pattern.value;
  }

  Future<void> setPattern(VibrationPattern pattern) =>
      _callPattern.setPattern(pattern);
}

final bandAlertsCallPatternProvider =
    NotifierProvider<BandAlertsCallPatternNotifier, VibrationPattern>(
      BandAlertsCallPatternNotifier.new,
    );
