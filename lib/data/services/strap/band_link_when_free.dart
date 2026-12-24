import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';

/// Short strap jobs a page starts by itself, such as reading a setting.
extension BandLinkWhenFree on BandSessionService {
  /// [BandSessionService.withLink], but waits while a sync or another short
  /// job holds the strap instead of failing "Strap busy". A raw dump runs for
  /// many minutes, so that one still fails at once. With [connect] false a
  /// link that closed meanwhile stays closed and this throws.
  Future<T> withLinkWhenFree<T>(
    BandSessionOp op,
    Future<T> Function(BandLink link) body, {
    bool connect = true,
  }) async {
    for (var attempt = 0; ; attempt++) {
      if (!connect && !snapshot.value.isConnected) {
        throw const BandUnavailable('Strap is not connected');
      }
      try {
        return await withLink(op, body);
      } on BandUnavailable catch (error) {
        final holder = error.heldBy;
        if (holder == null || holder == BandSessionOp.dump || attempt == 3) {
          rethrow;
        }
        await waitWhileHeldBy(holder, timeout: const Duration(seconds: 90));
      }
    }
  }
}
