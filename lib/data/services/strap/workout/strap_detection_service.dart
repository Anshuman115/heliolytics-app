import 'package:get/get.dart';

import 'package:heliolytics/data/services/storage/settings_store.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_constants.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/link/strap_exchange.dart';

enum StrapDetectionSensitivity { high, standard, low }

/// The strap did not take a detection setting; the stored value stays.
class StrapDetectionFailure implements Exception {
  const StrapDetectionFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The strap's own workout detection. The strap does not report it, so these
/// are the last values it accepted from this app; null before the first one.
class StrapDetectionService extends GetxService {
  StrapDetectionService(this._store, this._band)
    : enabled = Rxn(_store.getBool(enabledKey)),
      sensitivity = Rxn(
        StrapDetectionSensitivity.values.asNameMap()[_store.getString(
          sensitivityKey,
        )],
      );

  static const String enabledKey = 'strap_detection';
  static const String sensitivityKey = 'strap_detection_sensitivity';

  /// `05 group version 00 count`, for one entry of the workout group.
  static const List<int> _oneEntry = [0x05, 0x09, 0x01, 0x00, 0x01];

  final SettingsStore _store;
  final BandSessionService _band;

  final Rxn<bool> enabled;
  final Rxn<StrapDetectionSensitivity> sensitivity;

  Future<void> setEnabled(bool on) async {
    await _write([
      0x40,
      0x11,
      ...on ? const [0x01, 0xdf] : const [0x00],
    ]);
    await _store.set(enabledKey, on);
    enabled.value = on;
  }

  Future<void> setSensitivity(StrapDetectionSensitivity value) async {
    await _write([0x42, 0x10, value.index]);
    await _store.set(sensitivityKey, value.name);
    sensitivity.value = value;
  }

  /// Forget: another strap has its own settings.
  Future<void> forgetStrap() async {
    await _store.remove(enabledKey);
    await _store.remove(sensitivityKey);
    enabled.value = null;
    sensitivity.value = null;
  }

  Future<void> _write(List<int> entry) async {
    _band.endOwnerHold();
    final bool accepted;
    try {
      final reply = await _band.withLink(
        BandSessionOp.strapConfig,
        (link) => strapExchange(
          link,
          strapHealthConfigEndpoint,
          [..._oneEntry, ...entry],
          isReply: (reply) =>
              reply.length >= 2 && reply[0] == strapHealthConfigAck,
        ),
      );
      accepted = reply?[1] == 0x01;
    } on BandUnavailable catch (e) {
      throw StrapDetectionFailure(e.message);
    }
    if (!accepted) {
      throw const StrapDetectionFailure('The strap did not accept the change.');
    }
  }
}
