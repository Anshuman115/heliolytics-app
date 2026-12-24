import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/models/band_alerts_runtime.dart';

void main() {
  test('alerts that are still being set up never read as a lost strap', () {
    // Switched on a moment ago, nothing reported yet.
    for (final linkUp in [true, false]) {
      expect(
        bandAlertsRunState(runtime: BandAlertsRuntime.off, linkUp: linkUp),
        BandAlertsRunState.connecting,
      );
    }
    // The link is back and takes its five second setup.
    expect(
      bandAlertsRunState(
        runtime: BandAlertsRuntime.waitingForStrap,
        linkUp: true,
      ),
      BandAlertsRunState.connecting,
    );
    expect(
      bandAlertsRunState(
        runtime: BandAlertsRuntime.waitingForStrap,
        linkUp: false,
      ),
      BandAlertsRunState.disconnected,
    );
  });
}
