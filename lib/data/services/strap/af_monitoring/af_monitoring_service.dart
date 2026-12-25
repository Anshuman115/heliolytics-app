import 'package:get/get.dart';

import 'package:heliolytics/data/services/storage/settings_store.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';

/// The strap did not take the AF monitoring switch; the stored value stays.
class AfMonitoringFailure implements Exception {
  const AfMonitoringFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The irregular rhythm monitoring switch kept on the phone. It starts off.
/// A change goes to the strap first; only a write the strap accepted is
/// stored. The setting is not sent again on connect.
class AfMonitoringService extends GetxService {
  AfMonitoringService(this._store, this._band)
    : enabled = RxBool(_store.getBool(storageKey) ?? false);

  final SettingsStore _store;
  final BandSessionService _band;

  static const String storageKey = 'af_monitoring';

  final RxBool enabled;

  /// Writes [on] to the strap, then stores it. Throws [AfMonitoringFailure]
  /// when the strap is unavailable or does not accept the write; the stored
  /// value is then unchanged.
  Future<void> setEnabled(bool on) async {
    _band.endOwnerHold();
    final bool accepted;
    try {
      accepted = await _band.withLink(
        BandSessionOp.strapConfig,
        (link) => link.writeAfMonitoring(on),
      );
    } on BandUnavailable catch (e) {
      throw AfMonitoringFailure(e.message);
    }
    if (!accepted) {
      throw const AfMonitoringFailure('The strap did not accept the write.');
    }
    await _store.setRx(enabled, storageKey, on);
  }
}
