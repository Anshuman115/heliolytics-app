import 'package:heliolytics/strap/link/band_link.dart';

const int zeppServicesEndpoint = 0x0000;
const int zeppServicesGetListCmd = 0x03;

/// Requests the ZeppOS service list on endpoint 0x0000.
class ZeppServiceRegistry {
  final void Function(String) log;
  ZeppServiceRegistry({required this.log});

  Future<bool> requestServices(BandLink link) async {
    log('→ zepp service list');
    final waiter = link.awaitEndpointPayload(zeppServicesEndpoint);
    final ok = await link.sendEndpointPayload(zeppServicesEndpoint, [
      zeppServicesGetListCmd,
    ], encrypt: false);
    if (!ok) {
      link.cancelEndpointPayload(zeppServicesEndpoint);
      return false;
    }
    final reply = await waiter;
    if (reply == null || reply.isEmpty) {
      log('• service list timeout (continuing)');
      return true;
    }
    log('✓ service list received (${reply.length}B)');
    return true;
  }
}
