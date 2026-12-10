import 'package:heliolytics/app/data/services/strap/endpoint_list/strap_endpoint_list.dart';
import 'package:heliolytics/app/data/services/strap/link/band_link.dart';

class ZeppServiceRegistry {
  final void Function(String) log;
  ZeppServiceRegistry({required this.log});

  /// Sends the endpoint-list request and returns the parsed list. Null when
  /// the strap did not answer or the reply did not parse; the link then treats
  /// every endpoint as listed. The list stays on the link for the sync on the
  /// same connection.
  Future<StrapEndpointList?> requestServices(BandLink link) async {
    log('→ zepp service list');
    final list = await link.readEndpointList();
    if (list == null) {
      log('• service list unavailable (every endpoint counts as listed)');
    } else {
      log(
        '✓ service list received '
        '(${list.raw.length}B, ${list.entries.length} endpoints)',
      );
    }
    return list;
  }
}
