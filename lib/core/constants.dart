const String huamiServiceUUID = '0000fee0-0000-1000-8000-00805f9b34fb';
const String chunkedWriteUUID = '00000016-0000-3512-2118-0009af100700';

/// Chunked notify characteristic (0x0017) — used for auth responses.
const String chunkedNotifyUUID = '00000017-0000-3512-2118-0009af100700';

/// Deprecated alias for [chunkedNotifyUUID]. Kept for backward compatibility.
/// (no importers — kept for source compatibility with external tools)
const String chunkedReadUUID = chunkedNotifyUUID;
const String activityControlUUID = '00000004-0000-3512-2118-0009af100700';
const String activityDataUUID = '00000005-0000-3512-2118-0009af100700';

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
const String appDocsSubdir = 'heliolytics';
const String authKeyStorageKey = 'heliolytics.auth_key';
const String strapMacStorageKey = 'heliolytics.strap_mac';
const String strapSetupPendingStorageKey = 'heliolytics.strap_setup_pending';
const String strapBatteryStorageKey = 'heliolytics.strap_battery';
const String userProfileStorageKey = 'heliolytics.user_profile';
const String onboardingCompleteStorageKey = 'heliolytics.onboarding_complete';

/// Secure-storage slots for the API origin and phone key.
const String apiBaseUrlStorageKey = 'api_base_url';
const String apiKeyStorageKey = 'api_key';

/// Hive box name for the per-day bundle cache (see DailyBundleCacheStorage).
/// Opened once at app startup in main.dart.
const String cachedDaysBoxName = 'cached_days_box';

/// Shown when strap sync is blocked until Cloud API is configured.
const String cloudApiRequiredBeforeSyncMessage =
    'Configure Cloud API in Settings before syncing.';

/// Proactive UI hint before the user taps Sync.
const String cloudApiSetupHintMessage =
    'Add your API URL and key in Settings → Cloud API before your first strap sync.';

/// Overlap when resuming from backend [dataThrough] (avoids boundary gaps).
const int syncCoverageOverlapMinutes = 60;

/// First strap sync backfills this many days when backend has no data.
/// After the first successful ingest, per-type server coverage controls the
/// fetch window and normal syncs remain incremental.
const int initialSyncBackfillDays = 20;

/// API read window for daily metrics UI (not BLE fetch depth).
const int devFetchWindowDays = 10;

/// API read window for workouts list (not BLE fetch depth).
const int devWorkoutFetchDays = 90;

/// Home trend + heatmap window (days).
const int homeTrendDays = 7;

/// API read window for auto-detected activity sessions.
const int devActivitySessionFetchDays = 90;

// ── Health monitor baselines ────────────────────────────────────────────────
// A reading is judged against the user's own history, not a population norm:
// a 35 ms HRV is unremarkable for one person and low for another.

/// Prior days considered when building a personal baseline.
const int healthBaselineWindowDays = 30;

/// Below this many prior days there is no baseline — the card says so rather
/// than inventing a "typical" from two readings.
const int healthBaselineMinDays = 3;

/// Minimum half-width of a typical band, per metric. Without a floor, a very
/// steady metric yields a hair-thin band and every trivial wobble reads as
/// abnormal.
const double healthBandFloorRespRate = 1.0; // br/min
const double healthBandFloorRestingHr = 3.0; // bpm
const double healthBandFloorHrv = 5.0; // ms

/// Skin temperature is shown as deviation from baseline; this is the band
/// either side of it that counts as normal.
const double healthSkinTempBandC = 0.2;

/// Blood oxygen has a genuine clinical range, so it is not baseline-relative.
const double healthSpo2MinPct = 95;
const double healthSpo2MaxPct = 100;

const int metricProgressSleepMax = 100;
const int metricProgressStressMax = 100;

// ── Stress bands ────────────────────────────────────────────────────────────
// The strap reports stress 0–100 (type code 0x13, one reading per minute).
// These thresholds follow the band's own relaxed/normal/medium/high grading,
// collapsed to three bands for display.

/// At or above this, stress reads as medium.
const double stressMediumMin = 40;

/// At or above this, stress reads as high.
const double stressHighMin = 80;

/// Full scale of the stress gauge.
const double stressGaugeMax = 100;

/// Longer than this between stress samples means the band was off the wrist.
/// The trace breaks rather than drawing a straight line across the gap.
const int stressTraceGapMins = 10;
const int metricProgressHrvMax = 120;
const int metricProgressPaiMax = 100;

/// Avoid reconnecting and re-uploading on every cold app launch. Manual sync
/// is never throttled and backend coverage remains the fetch authority.
const Duration autoSyncCooldown = Duration(minutes: 15);
const int metricProgressRhrMin = 40;
const int metricProgressRhrMax = 100;
const int metricTrendWeekDays = 7;
const int metricTrendMonthDays = 30;
const int metricTrendSixMonthsDays = 180;
const int chunkReceiveTimeoutSec = 5;

const String batteryServiceUuid = '0000180f-0000-1000-8000-00805f9b34fb';
const String batteryLevelUuid = '00002a19-0000-1000-8000-00805f9b34fb';

/// Standard BLE Heart Rate service + Heart Rate Measurement characteristic.
const String heartRateServiceUuid = '0000180d-0000-1000-8000-00805f9b34fb';
const String heartRateMeasurementUuid = '00002a37-0000-1000-8000-00805f9b34fb';

/// ZeppOS encrypted endpoint for live HR control (0x001d).
const int liveHrControlEndpoint = 0x001d;
const List<int> liveHrStartCommand = [0x04, 0x01];
const List<int> liveHrContinueCommand = [0x04, 0x02];
const List<int> liveHrStopCommand = [0x04, 0x00];
const int liveHrKeepaliveIntervalSec = 1;
const int liveHrNotifyFlagsByte = 0;
const int liveHrSampleBufferMax = 60;

/// ZeppOS find-device endpoint (0x001a) — motor proof / test vibration.
const int findDeviceEndpoint = 0x001a;
const int findDeviceCapabilitiesRequest = 0x01;
const int findDeviceStart = 0x03;
const int findDeviceStopFromPhone = 0x06;
const int motorProofCapabilitiesDelayMs = 200;
const int motorProofBuzzDurationSec = 3;
const int bandAlertBuzzMsApp = 300;
const int motorProofWarmIdleSec = 120;
const int helioSettingsTabIndex = 3;
// Tab navigation floats over shell pages, so the final card must scroll clear
// of it instead of ending underneath the overlay.
const double shellContentBottomPadding = 220;

/// Band alerts prefs (secure store keys).
const String bandAlertsEnabledKey = 'band_alerts_enabled';
const String bandAlertsForwardCallsKey = 'band_alerts_forward_calls';
const String bandAlertsCallsOnlyKey = 'band_alerts_calls_only';
const String bandAlertsAllowlistKey = 'band_alerts_allowlist';
const String bandAlertsAppPatternsKey = 'band_alerts_app_patterns';
const String bandAlertsCallPatternKey = 'band_alerts_call_pattern';
const List<int> bandAlertsDefaultAppPatternMs = [300, 600];
const List<int> bandAlertsDefaultCallPatternMs = [300, 200, 600, 2000];
const int bandAlertsCallPatternRepeatGapMs = 200;

/// Android package ids for suggested notification allowlist starters.
const List<MapEntry<String, String>> bandAlertsSuggestedApps = [
  MapEntry('com.whatsapp', 'WhatsApp'),
  MapEntry('org.telegram.messenger', 'Telegram'),
  MapEntry('com.snapchat.android', 'Snapchat'),
  MapEntry('com.google.android.gm', 'Gmail'),
  MapEntry('com.reddit.frontpage', 'Reddit'),
  MapEntry('com.linkedin.android', 'LinkedIn'),
  MapEntry('com.Slack', 'Slack'),
  MapEntry('com.google.android.apps.messaging', 'Messages'),
];

const String bandAlertsMethodChannel = 'com.heliolytics/band_alerts';
const String bandAlertsEventChannel = 'com.heliolytics/band_alerts_events';

/// Notifications + calls (endpoint 0x001e, encrypted).
const int notificationEndpoint = 0x001e;
const int notificationCapsRequest = 0x01;
const int notificationCmdSend = 0x03;
const int notificationTypeCall = 0x03;
const int notificationTypeApp = 0xfa;
const int notificationSubcmdShow = 0x00;
const int notificationCallStateStart = 0x00;
const int notificationCallStateEnd = 0x02;
const int bandAlertsMaxNotificationBodyLen = 240;
const int zeppServicesEndpoint = 0x0000;
const int zeppServicesGetListCmd = 0x03;

/// Phone pairing (endpoint 0x000b, encrypted).
const int phonePairEndpoint = 0x000b;
const int phonePairCapsRequest = 0x01;
const int phonePairStartCmd = 0x05;
const int phonePairEnabledSetCmd = 0x08;

/// Vibration patterns (endpoint 0x0018, encrypted).
const int vibrationPatternEndpoint = 0x0018;
const int vibrationPatternSetCmd = 0x03;
const int vibrationPatternTestBuzz = 0x01;
const int vibrationTypeAppAlerts = 0x00;
const int vibrationTypeIncomingCall = 0x01;

const int bandAlertsInitStepDelayMs = 250;
const int bandAlertsForegroundNotificationId = 41001;

const int spo2HeaderByte = 0x02;
const int spo2RecordSize = 65;
const int napRecordStride = 9;
const int napMinDurationSec = 45 * 60;
const int napMinStartHourIst = 11;

/// HR-zone lower bounds as a fraction of max HR (rest + standard 5-zone model).
/// Zone i spans [hrZoneLowerFractions[i], next) of max HR.
const List<double> hrZoneLowerFractions = [0.0, 0.5, 0.6, 0.7, 0.8, 0.9];
const int defaultMaxHrFallback = 190;

/// Log file rotation: max size per file before rolling to the next slot.
const int logFileMaxBytes = 1024 * 1024; // 1 MB
/// Number of rotated log files kept on disk (app-0.jsonl .. app-{N-1}.jsonl).
const int logFileCount = 5;
const String logFileDirName = 'logs';
const String logFilePrefix = 'app-';
const String logFileExtension = '.jsonl';
