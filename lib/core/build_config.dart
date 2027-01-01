import 'package:flutter/foundation.dart';

/// True in a debug build only. Fixtures and the screens and controls that
/// depend on them exist when this is true; release and profile builds both
/// leave them out, because neither can serve a fixture.
const bool debugBuild = kDebugMode;

/// Demo data for screen review without a server, from
/// `--dart-define=HELIO_DEMO=true`: every API read comes from
/// `assets/fixtures/demo/`. Never on in a release or profile build.
const bool demoMode = bool.fromEnvironment('HELIO_DEMO') && debugBuild;

/// The Rybbit site the app's usage counts go to. Only the published release
/// sets it, so a build made from the source sends nothing.
const String usageSiteId = demoMode
    ? ''
    : String.fromEnvironment('HELIO_RYBBIT_SITE_ID');

/// Where usage counts go: the maker's own Rybbit server.
const String usageUrl = 'https://heartbeat.anshuman115.in/beat/track';

const String _releaseApiOverride = String.fromEnvironment('HELIO_RELEASE_API');

/// Where the update check asks. A debug build can point it at a local fake
/// release with `--dart-define=HELIO_RELEASE_API=http://10.0.2.2:8000`.
const String releaseApiBase = debugBuild && _releaseApiOverride != ''
    ? _releaseApiOverride
    : 'https://api.github.com';
