import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';

/// Stubs `connectStrap` on a mocked [band] over its stubbed `open`, the way the
/// service connects.
void stubConnectStrap(BandSessionService band) {
  when(() => band.connectStrap()).thenAnswer((_) async {
    try {
      (await band.open(BandSessionOp.strapConfig)).release();
      return null;
    } on BandUnavailable catch (error) {
      return error;
    }
  });
}
