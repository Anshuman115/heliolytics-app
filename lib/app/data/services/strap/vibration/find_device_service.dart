import 'package:heliolytics/app/data/services/strap/link/band_link.dart';

const int findDeviceEndpoint = 0x001a;
const int findDeviceCapabilitiesRequest = 0x01;
const int findDeviceStart = 0x03;
const int findDeviceStopFromPhone = 0x06;
const int motorProofCapabilitiesDelayMs = 200;
const int motorProofBuzzDurationSec = 3;

class FindDeviceService {
  final void Function(String) log;

  FindDeviceService({required this.log});

  /// Buzzes for [motorProofBuzzDurationSec]. The first buzz of a connection
  /// sends the capabilities request first. [onBuzzing] fires once the strap is
  /// about to buzz. Throws when a send fails.
  Future<void> buzz(BandLink link, {required void Function() onBuzzing}) async {
    if (!link.findDeviceCapabilitiesRequested) {
      await _send(link, findDeviceCapabilitiesRequest);
      link.findDeviceCapabilitiesRequested = true;
      // The strap sends no reply we could await; give it time to process.
      await Future<void>.delayed(
        const Duration(milliseconds: motorProofCapabilitiesDelayMs),
      );
    }
    onBuzzing();
    log('→ find device start');
    await _send(link, findDeviceStart);
    await Future<void>.delayed(
      const Duration(seconds: motorProofBuzzDurationSec),
    );
    log('→ find device stop');
    await _send(link, findDeviceStopFromPhone);
    log('✓ motor proof complete');
  }

  Future<void> _send(BandLink link, int cmd) =>
      link.sendEndpointPayload(findDeviceEndpoint, [cmd], encrypt: true);
}
