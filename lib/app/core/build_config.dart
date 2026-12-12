import 'package:flutter/foundation.dart';

/// Demo data for screen review without a server, from
/// `--dart-define=HELIO_DEMO=true`: every API read comes from
/// `assets/fixtures/demo/`. Never on in a release or profile build.
const bool demoMode = bool.fromEnvironment('HELIO_DEMO') && kDebugMode;

/// Optional API origin seed from `--dart-define=API_URL=...` at build time.
/// The API key is never seeded: it is entered through secure settings.
const String defaultApiUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: '',
);

/// Strap auth key and MAC — injected via `--dart-define=STRAP_AUTH_KEY=...`
/// and `--dart-define=STRAP_MAC=...` at build / run time.
/// When non-empty, main.dart seeds them into secure storage on first launch.
const String defaultStrapAuthKey = String.fromEnvironment(
  'STRAP_AUTH_KEY',
  defaultValue: '',
);
const String defaultStrapMac = String.fromEnvironment(
  'STRAP_MAC',
  defaultValue: '',
);
