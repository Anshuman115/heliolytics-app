import 'package:heliolytics/core/constants.dart';
import 'package:heliolytics/strap/link/band_link.dart';

/// Find-device buzz over endpoint 0x001a (encrypted).
class FindDeviceService {
  final void Function(String) log;

  FindDeviceService({required this.log});

  /// Buzzes for [motorProofBuzzDurationSec]. A freshly connected strap needs
  /// the capabilities request first, so pass [requestCapabilities] only then.
  /// [onBuzzing] fires once the strap is about to buzz.
  Future<void> buzz(
    BandLink link, {
    void Function()? onBuzzing,
    bool requestCapabilities = true,
  }) async {
    if (requestCapabilities) {
      await _sendEncrypted(link, findDeviceCapabilitiesRequest);
      // The strap sends no reply we could await; give it time to process.
      await Future<void>.delayed(
        const Duration(milliseconds: motorProofCapabilitiesDelayMs),
      );
    }
    onBuzzing?.call();
    log('→ find device start');
    await _sendEncrypted(link, findDeviceStart);
    await Future<void>.delayed(
      const Duration(seconds: motorProofBuzzDurationSec),
    );
    log('→ find device stop');
    await _sendEncrypted(link, findDeviceStopFromPhone);
    log('✓ motor proof complete');
  }

  Future<void> _sendEncrypted(BandLink link, int cmd) async {
    final ok = await link.sendEndpointPayload(
      findDeviceEndpoint,
      [cmd],
      encrypt: true,
    );
    if (!ok) {
      throw StateError('Encrypted send failed (0x${cmd.toRadixString(16)})');
    }
  }
}
