import 'package:flutter/foundation.dart';

/// Demo data for screen review without a server, from
/// `--dart-define=HELIO_DEMO=true`: every API read comes from
/// `assets/fixtures/demo/`. Never on in a release or profile build.
const bool demoMode = bool.fromEnvironment('HELIO_DEMO') && kDebugMode;

/// Optional API origin seed from `config.json` via
/// `--dart-define-from-file=config.json`.
const String defaultApiUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: '',
);

/// Optional phone API key seed (`kid.secret`) from `config.json` via
/// `--dart-define-from-file=config.json`. It is compiled into the binary, so
/// never set it for a build that leaves the owner's phone.
const String defaultApiKey = String.fromEnvironment(
  'API_KEY',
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
