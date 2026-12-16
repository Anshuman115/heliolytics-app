import 'package:flutter/foundation.dart';

import 'package:heliolytics/app/routes/app_routes.dart';

/// Screens with no strap protocol behind them yet: Alarms, HR alerts,
/// Off-body reminder and Actions.
const Set<String> _withoutStrapProtocol = {
  Routes.strapAlarms,
  Routes.strapHrAlerts,
  Routes.strapOffBody,
  Routes.strapActions,
};

bool _release = kReleaseMode;

/// Whether the screen at [route] is hidden: release builds register no route
/// for it and draw no row that opens it. Debug builds show every screen.
bool releaseHidden(String route) =>
    _release && _withoutStrapProtocol.contains(route);

/// Makes [releaseHidden] answer as a release build does, for tests.
@visibleForTesting
void debugSetRelease(bool release) => _release = release;
