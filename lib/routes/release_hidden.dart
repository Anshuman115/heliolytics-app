import 'package:flutter/foundation.dart';

import 'package:heliolytics/core/build_config.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Screens that only a fixture can fill: HR alerts has no strap protocol yet,
/// Backup has no phone capabilities outside demo, and the server has no route
/// yet for the five health pages (WP-41). Remove a page here when it is served.
const Set<String> _fixtureOnly = {
  Routes.strapHrAlerts,
  Routes.backup,
  Routes.healthEnergy,
  Routes.healthVo2Max,
  Routes.healthHeartPoints,
  Routes.healthActiveMinutes,
  Routes.healthHabitAge,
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
