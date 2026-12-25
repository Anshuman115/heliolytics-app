import 'package:flutter/foundation.dart';

import 'package:heliolytics/core/build_config.dart';

bool _debug = debugBuild;

/// True when this build cannot serve fixtures, so a control that only a
/// fixture can fill is not drawn. It is true in release and in profile
/// builds, and false in debug builds.
bool get releaseHiddenControls => !_debug;

/// Makes [releaseHiddenControls] answer as a release or
/// profile build does, for tests.
@visibleForTesting
void debugSetRelease(bool release) => _debug = !release;
