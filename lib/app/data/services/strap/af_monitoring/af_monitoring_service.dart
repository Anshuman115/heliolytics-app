import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';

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
  AfMonitoringService(this._store, this._band);

  final AuthKeyStore _store;
  final BandSessionService _band;

  static const String storageKey = 'af_monitoring';

  final RxBool enabled = false.obs;

  /// Reads the stored switch once at startup.
  Future<AfMonitoringService> init() async {
    enabled.value = await read();
    return this;
  }

  /// The stored switch; only the on value counts as on.
  Future<bool> read() async => await _store.read(storageKey) == '1';

  /// Writes [on] to the strap, then stores it. Throws [AfMonitoringFailure]
  /// when the strap is unavailable or does not accept the write; the stored
  /// value is then unchanged.
  Future<void> setEnabled(bool on) async {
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
    await _store.write(storageKey, on ? '1' : '0');
    enabled.value = on;
  }
}
