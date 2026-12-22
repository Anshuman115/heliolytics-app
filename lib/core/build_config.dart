import 'package:flutter/foundation.dart';

/// True in a debug build only. Fixtures and the screens and controls that
/// depend on them exist when this is true; release and profile builds both
/// leave them out, because neither can serve a fixture.
const bool debugBuild = kDebugMode;

/// Demo data for screen review without a server, from
/// `--dart-define=HELIO_DEMO=true`: every API read comes from
/// `assets/fixtures/demo/`. Never on in a release or profile build.
const bool demoMode = bool.fromEnvironment('HELIO_DEMO') && debugBuild;

/// The Cloud API origin, from `config.json` via
/// `--dart-define-from-file=config.json`.
const String buildApiUrl = String.fromEnvironment('API_URL');

/// The phone API key (`kid.secret`), from `config.json` via
/// `--dart-define-from-file=config.json`. It is compiled into the binary, so
/// never set it for a build that leaves the owner's phone.
const String buildApiKey = String.fromEnvironment('API_KEY');
