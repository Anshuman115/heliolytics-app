import 'package:heliolytics/app/data/services/strap/link/band_link.dart';

const int zeppServicesEndpoint = 0x0000;
const int zeppServicesGetListCmd = 0x03;

class ZeppServiceRegistry {
  final void Function(String) log;
  ZeppServiceRegistry({required this.log});

  /// Throws when the request cannot be sent. A missing reply is not an error.
  Future<void> requestServices(BandLink link) async {
    log('→ zepp service list');
    final waiter = link.awaitEndpointPayload(zeppServicesEndpoint);
    await link.sendEndpointPayload(zeppServicesEndpoint, [
      zeppServicesGetListCmd,
    ], encrypt: false);
    final reply = await waiter;
    if (reply == null || reply.isEmpty) {
      log('• service list timeout (continuing)');
      return;
    }
    log('✓ service list received (${reply.length}B)');
  }
}
