import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_app_patterns_storage.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_call_pattern_storage.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_prefs_storage.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_provider.dart';

/// The only construction site of [BandAlertsService].
final bandAlertsServiceProvider = Provider<BandAlertsService>((ref) {
  final service = BandAlertsService(
    band: ref.read(bandSessionServiceProvider),
    prefs: ref.read(bandAlertsPrefsStorageProvider),
    appPatterns: BandAlertsAppPatterns(
      ref.read(bandAlertsAppPatternsStorageProvider),
    ),
    callPattern: BandAlertsCallPattern(
      ref.read(bandAlertsCallPatternStorageProvider),
    ),
  );
  ref.onDispose(() => service.onDelete());
  return service;
});

/// Old screens' view of [BandAlertsService] until Riverpod is removed
/// (ticket 105).
class BandAlertsNotifier extends Notifier<BandAlertsState> {
  late BandAlertsService _service;

  @override
  BandAlertsState build() {
    ref.keepAlive();
    _service = ref.read(bandAlertsServiceProvider);
    final sub = _service.alerts.listen((next) => state = next);
    ref.onDispose(sub.cancel);
    _service.start();
    return _service.alerts.value;
  }

  Future<void> requestPermissions() => _service.requestPermissions();

  Future<bool> setEnabled(bool enabled) => _service.setEnabled(enabled);

  Future<void> retry() => _service.retry();

  Future<void> onAppResumed() => _service.onAppResumed();

  Future<void> setForwardCalls(bool value) => _service.setForwardCalls(value);

  Future<void> setCallsOnly(bool value) => _service.setCallsOnly(value);

  Future<void> togglePackage(String packageId, bool selected) =>
      _service.togglePackage(packageId, selected);
}

final bandAlertsProvider =
    NotifierProvider<BandAlertsNotifier, BandAlertsState>(
      BandAlertsNotifier.new,
    );
