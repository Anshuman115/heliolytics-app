import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/band_alerts/band_alerts_provider.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/app/data/models/vibration_pattern.dart';

/// Old screens' view of [BandAlertsAppPatterns] until Riverpod is removed
/// (ticket 105).
class BandAlertsAppPatternsNotifier
    extends Notifier<Map<String, VibrationPattern>> {
  late BandAlertsAppPatterns _patterns;

  @override
  Map<String, VibrationPattern> build() {
    ref.keepAlive();
    _patterns = ref.read(bandAlertsServiceProvider).appPatterns;
    final sub = _patterns.patterns.listen((next) => state = next);
    ref.onDispose(sub.cancel);
    _patterns.start();
    return _patterns.patterns.value;
  }

  VibrationPattern patternFor(String packageId) =>
      _patterns.patternFor(packageId);

  Future<void> setPattern(String packageId, VibrationPattern pattern) =>
      _patterns.setPattern(packageId, pattern);
}

final bandAlertsAppPatternsProvider =
    NotifierProvider<
      BandAlertsAppPatternsNotifier,
      Map<String, VibrationPattern>
    >(BandAlertsAppPatternsNotifier.new);
