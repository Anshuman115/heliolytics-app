import 'package:flutter/foundation.dart';

import 'package:heliolytics/app/core/build_config.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Screens that only a fixture can fill: Alarms, HR alerts, Off-body reminder
/// and Actions have no strap protocol yet, and Phone alert options reads its
/// defaults from a capability fixture.
const Set<String> _fixtureOnly = {
  Routes.strapAlarms,
  Routes.strapHrAlerts,
  Routes.strapOffBody,
  Routes.strapActions,
  Routes.phoneAlertOptions,
};

bool _debug = debugBuild;

/// True when this build cannot serve fixtures, so a control that only a
/// fixture can fill is not drawn. It is true in release and in profile
/// builds, and false in debug builds.
bool get releaseHiddenControls => !_debug;

/// Whether the screen at [route] is hidden: builds outside debug register no
/// route for it and draw no row that opens it. Debug builds show every screen.
bool releaseHidden(String route) =>
    releaseHiddenControls && _fixtureOnly.contains(route);

/// Makes [releaseHidden] and [releaseHiddenControls] answer as a release or
/// profile build does, for tests.
@visibleForTesting
void debugSetRelease(bool release) => _debug = !release;
