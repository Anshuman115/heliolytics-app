import 'package:get/get.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';

/// Calls [then] each time another operation, such as a sync, gives the strap
/// back. Live heart rate's own start and stop do not count, so a failed start
/// cannot retry itself in a loop.
Worker onStrapReleased(BandSessionService band, void Function() then) {
  var holder = band.snapshot.value.activeOp;
  return ever(band.snapshot, (next) {
    final before = holder;
    holder = next.activeOp;
    if (holder != BandSessionOp.none) return;
    if (before == BandSessionOp.none || before == BandSessionOp.liveHr) return;
    // Not from inside the change: the start takes the strap lock itself.
    Future<void>.microtask(then);
  });
}
