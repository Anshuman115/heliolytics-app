import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/models/ai_settings.dart';
import 'package:heliolytics/data/models/band_alerts_config.dart';
import 'package:heliolytics/data/models/band_alerts_readiness.dart';
import 'package:heliolytics/data/models/band_alerts_runtime.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/strap_battery_status.dart';
import 'package:heliolytics/data/models/user_profile_details.dart';
import 'package:heliolytics/data/models/your_normal.dart';
import 'package:heliolytics/data/services/ai/ai_settings_service.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/your_normal_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/you/controllers/you_controller.dart';

import '../updates/updates_test_support.dart';
import '../../support/ai_settings.dart';
import '../../support/test_server.dart';

/// The day the You page is opened on in the fixtures.
const String youTodayKey = '2026-12-11';

/// Days in the window with no value the records card shows.
const Set<int> _quietDays = {2, 7, 13, 18, 24, 27};

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

/// Service mocks the You controller takes.
class YouMocks {
  final MockProfileService profile = MockProfileService();
  final MockDailyMetricsService metrics = MockDailyMetricsService();
  final MockYourNormalService normal = MockYourNormalService();
  final MockAuthKeyStorage auth = MockAuthKeyStorage();
  final MockBandAlertsService bandAlerts = MockBandAlertsService();
  final MockBandSessionService band = MockBandSessionService();
  final MockSyncOrchestratorService sync = MockSyncOrchestratorService();
  final MockAiSettingsService ai = MockAiSettingsService();
}

class MockProfileService extends Mock
    with _ServiceLifecycle
    implements ProfileService {}

class MockDailyMetricsService extends Mock
    with _ServiceLifecycle
    implements DailyMetricsService {}

class MockYourNormalService extends Mock
    with _ServiceLifecycle
    implements YourNormalService {}

class MockAuthKeyStorage extends Mock implements AuthKeyStorage {}

class MockBandAlertsService extends Mock
    with _ServiceLifecycle
    implements BandAlertsService {}

class MockBandSessionService extends Mock
    with _ServiceLifecycle
    implements BandSessionService {}

class MockSyncOrchestratorService extends Mock
    with _ServiceLifecycle
    implements SyncOrchestratorService {}

class MockAiSettingsService extends Mock
    with _ServiceLifecycle
    implements AiSettingsService {}

DayMetric youDay(
  String dayKey, {
  int? steps,
  int? readiness,
  int? sleepMins,
  int? sleepScore,
  double? trainingLoad,
  int workoutCount = 0,
  int autoActivityCount = 0,
}) => DayMetric(
  dayKey: dayKey,
  steps: steps,
  readiness: readiness,
  sleepMins: sleepMins,
  sleepScore: sleepScore,
  trainingLoad: trainingLoad,
  workoutCount: workoutCount,
  autoActivityCount: autoActivityCount,
);

/// The 30 days ending [youTodayKey] as the loaded frame draws them: best sleep
/// 8h 52m, peak recovery 91, max load 18.6, 24 active days and 271k steps.
List<DayMetric> youFullDays() => [
  for (var index = 0; index < YouController.recordDays; index++)
    youDay(
      shiftDayKey(youTodayKey, -(YouController.recordDays - 1 - index)),
      steps: _quietDays.contains(index) ? 5000 : (index == 15 ? 11000 : 10000),
      readiness: index == 29 ? 78 : (index == 16 ? 91 : 60 + index),
      sleepMins: index == 8 ? 532 : (index == 29 ? 431 : 380 + index),
      sleepScore: index == 8 || index == 29 ? 86 : 70 + (index % 10),
      trainingLoad: index == 9
          ? 18.6
          : (index == 29 ? 11.2 : 5.0 + (index % 7) * 0.5),
      workoutCount: _quietDays.contains(index) || !index.isEven ? 0 : 1,
      autoActivityCount: _quietDays.contains(index) || index.isEven ? 0 : 1,
    ),
];

/// The loaded days with today's two scores left out.
List<DayMetric> youDaysWithoutTodayScores() => [
  for (final day in youFullDays())
    day.dayKey == youTodayKey
        ? youDay(
            day.dayKey,
            steps: day.steps,
            trainingLoad: day.trainingLoad,
            workoutCount: day.workoutCount,
            autoActivityCount: day.autoActivityCount,
            sleepMins: day.sleepMins,
          )
        : day,
];

/// Two record days, today carrying both scores: one fewer than
/// [YouController.recordMinDays], so the card says no records yet.
List<DayMetric> youTwoRecordDays() => [
  youDay(shiftDayKey(youTodayKey, -2), steps: 4000),
  youDay(youTodayKey, readiness: 78, sleepScore: 86),
];

/// Three record days, the fewest that fill the records card.
List<DayMetric> youThreeRecordDays() => [
  ...youTwoRecordDays(),
  youDay(shiftDayKey(youTodayKey, -1), steps: 5000),
];

UserProfileDetails youProfileDetails() => UserProfileDetails(
  name: 'Anshu Tripathy',
  birthDate: DateTime.utc(1992, 4, 12),
  sex: 'male',
  heightCm: 178,
  weightKg: 72,
);

YourNormal youNormalDetails() => const YourNormal(
  dayKey: youTodayKey,
  baseline: YourNormalBaseline(nights: 30, of: 30),
  signals: [
    YourNormalSignal(id: 'hrv', today: 42, low: 38, high: 48),
    YourNormalSignal(id: 'rhr', today: 55, low: 53, high: 58),
    YourNormalSignal(id: 'breath', today: 14.2, low: 13.6, high: 15),
    YourNormalSignal(id: 'temp', today: 0.1, low: -0.3, high: 0.3),
  ],
);

const BandAlertsConfig youAlertsOn = BandAlertsConfig(
  enabled: true,
  allowedPackages: {'com.whatsapp'},
);

const BandAlertsConfig youAlertsOff = BandAlertsConfig(
  allowedPackages: {'com.whatsapp'},
);

const BandAlertsReadiness youAlertsGatesOpen = BandAlertsReadiness(
  notificationListenerGranted: true,
  phoneStateGranted: true,
  postNotificationsGranted: true,
);

const BandAlertsReadiness youAlertsGatesClosed = BandAlertsReadiness();

const BandAlertsState youAlertsForwardingState = BandAlertsState(
  config: youAlertsOn,
  readiness: youAlertsGatesOpen,
  runtime: BandAlertsRuntime.forwarding,
  isLoading: false,
);

/// Alerts on, gates open, the strap away.
const BandAlertsState youAlertsAwayState = BandAlertsState(
  config: youAlertsOn,
  readiness: youAlertsGatesOpen,
  runtime: BandAlertsRuntime.waitingForStrap,
  isLoading: false,
);

const BandAlertsState youAlertsOffState = BandAlertsState(
  config: youAlertsOff,
  readiness: youAlertsGatesOpen,
  runtime: BandAlertsRuntime.off,
  isLoading: false,
);

const BandAlertsState youAlertsSetupState = BandAlertsState(
  config: youAlertsOn,
  readiness: youAlertsGatesClosed,
  runtime: BandAlertsRuntime.actionNeeded,
  isLoading: false,
);

/// One OpenPencil state of the You page over mock services.
class YouFixture {
  YouFixture({
    List<DayMetric>? days,
    UserProfileDetails? profile,
    YourNormal? normal,
    this.band = youAlertsForwardingState,
    this.session = const BandSessionSnapshot(),
    this.keyRejected = false,
    this.phase,
    this.authKeySaved = true,
    this.recordsFailure,
    this.recordsPending = false,
    this.syncedAgo,
    this.profileFails = false,
    this.profileFailure = ApiFailureType.serverError,
    this.savedCopy = false,
    this.normalFails = false,
    this.deviceFails = false,
  }) : days = days ?? youFullDays(),
       profile = profile ?? youProfileDetails(),
       normal = normal ?? youNormalDetails();

  /// The full page OpenPencil draws with everything present.
  factory YouFixture.loaded({Duration? syncedAgo}) =>
      YouFixture(syncedAgo: syncedAgo);

  /// The reads are saved copies: the phone could not reach the server.
  factory YouFixture.offline({Duration? syncedAgo}) =>
      YouFixture(savedCopy: true, syncedAgo: syncedAgo);

  /// The profile read failed; every other read answers.
  factory YouFixture.profileFailed({Duration? syncedAgo}) =>
      YouFixture(profileFails: true, syncedAgo: syncedAgo);

  /// Fewer than [YouController.recordMinDays] days carry a card value.
  factory YouFixture.noRecords({Duration? syncedAgo}) =>
      YouFixture(days: youTwoRecordDays(), syncedAgo: syncedAgo);

  /// The profile has no name yet.
  factory YouFixture.profileEmpty({Duration? syncedAgo}) =>
      YouFixture(profile: const UserProfileDetails(), syncedAgo: syncedAgo);

  /// Today has neither a readiness nor a sleep score.
  factory YouFixture.scoresMissing({Duration? syncedAgo}) =>
      YouFixture(days: youDaysWithoutTodayScores(), syncedAgo: syncedAgo);

  /// The records run failed.
  factory YouFixture.recordsError({Duration? syncedAgo}) => YouFixture(
    recordsFailure: ApiFailureType.serverError,
    syncedAgo: syncedAgo,
  );

  /// The records run never answers.
  factory YouFixture.recordsLoading({Duration? syncedAgo}) =>
      YouFixture(recordsPending: true, syncedAgo: syncedAgo);

  /// Alerts off and every gate open.
  factory YouFixture.bandOff({Duration? syncedAgo}) =>
      YouFixture(band: youAlertsOffState, syncedAgo: syncedAgo);

  /// A permission or a forwarding target is missing.
  factory YouFixture.bandSetup({Duration? syncedAgo}) =>
      YouFixture(band: youAlertsSetupState, syncedAgo: syncedAgo);

  /// Alerts on and forwarding, the frame that matches the loaded one.
  factory YouFixture.bandForwarding({Duration? syncedAgo}) =>
      YouFixture(syncedAgo: syncedAgo);

  /// Alerts on and the strap away.
  factory YouFixture.bandDisconnected({Duration? syncedAgo}) =>
      YouFixture(band: youAlertsAwayState, syncedAgo: syncedAgo);

  /// No strap auth key on the phone.
  factory YouFixture.keyMissing({Duration? syncedAgo}) =>
      YouFixture(authKeySaved: false, syncedAgo: syncedAgo);

  final List<DayMetric> days;
  final UserProfileDetails profile;
  final YourNormal normal;
  final BandAlertsState band;
  final BandSessionSnapshot session;
  final BandConnectPhase? phase;

  /// True after the strap refused the saved key.
  bool keyRejected;
  final bool authKeySaved;
  final ApiFailureType? recordsFailure;
  final bool recordsPending;

  /// Ages the last sync by this much from the clock, so a capture draws the
  /// relative line OpenPencil draws, e.g. `Synced 12m ago`.
  final Duration? syncedAgo;
  final bool profileFails;

  /// How the profile read fails when [profileFails] is set.
  final ApiFailureType profileFailure;

  /// The reads are saved copies: the phone could not reach the server.
  final bool savedCopy;
  final bool normalFails;
  final bool deviceFails;

  final YouMocks mocks = YouMocks();

  /// The AI settings the page reads; a test sets the state it shows.
  final Rxn<AiSettings> ai = Rxn<AiSettings>(aiUnset);
  final ConnectivityState connectivity = ConnectivityState();

  /// The sync run the controller follows; a test moves it to end a run.
  final Rx<SyncRunSnapshot> run = Rx<SyncRunSnapshot>(const SyncRunSnapshot());

  /// When the last full sync finished, as the orchestrator holds it.
  final Rxn<DateTime> lastSyncDone = Rxn<DateTime>();

  /// What the connected strap reports; null with no live reading.
  final Rxn<StrapBatteryStatus> batteryStatus = Rxn<StrapBatteryStatus>();

  /// The day key the controller listens to; a test moves [clock] and calls its
  /// `refresh` to cross midnight.
  DateTime clock = dayKeyToDate(youTodayKey);
  late final TodayDayKeyService dayKeyService = TodayDayKeyService(
    now: () => clock,
  );

  final FakeReleases releases = FakeReleases();

  YouController build({String todayKey = youTodayKey}) {
    clock = dayKeyToDate(todayKey);
    _stub();
    if (savedCopy) {
      connectivity.markSavedCopy(DateTime.utc(2026, 12, 11, 5, 49));
    }
    return YouController(
      dayKey: dayKeyService,
      profile: mocks.profile,
      metrics: mocks.metrics,
      normal: mocks.normal,
      auth: mocks.auth,
      connectivity: connectivity,
      bandAlerts: mocks.bandAlerts,
      band: mocks.band,
      sync: mocks.sync,
      server: testServer(),
      releases: releases,
      ai: mocks.ai,
    );
  }

  YouController put({String todayKey = youTodayKey}) =>
      Get.put(build(todayKey: todayKey));

  void _stub() {
    when(() => mocks.profile.fetchProfile()).thenAnswer((_) async {
      if (profileFails) {
        throw ApiException(
          type: profileFailure,
          path: ProfileService.profilePath,
        );
      }
      return profile;
    });
    when(() => mocks.normal.fetchDay(youTodayKey)).thenAnswer((_) async {
      if (normalFails) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: YourNormalService.path,
        );
      }
      return normal;
    });
    when(
      () => mocks.metrics.fetchRange(
        from: shiftDayKey(youTodayKey, -(YouController.recordDays - 1)),
        to: youTodayKey,
      ),
    ).thenAnswer((_) {
      if (recordsPending) return Completer<List<DayMetric>>().future;
      final failure = recordsFailure;
      if (failure != null) {
        return Future<List<DayMetric>>.error(
          ApiException(type: failure, path: DailyMetricsService.path),
        );
      }
      return Future<List<DayMetric>>.value(days);
    });
    when(() => mocks.auth.readName()).thenAnswer((_) async {
      _failDevice();
      return 'Helio strap';
    });
    when(() => mocks.auth.readMac()).thenAnswer((_) async {
      _failDevice();
      return 'AA:BB:CC:DD:A3:F2';
    });
    final ago = syncedAgo;
    lastSyncDone.value = ago == null
        ? DateTime.utc(2026, 12, 11, 5, 49)
        : DateTime.now().subtract(ago);
    when(() => mocks.sync.lastSyncDone).thenReturn(lastSyncDone);
    when(() => mocks.band.batteryStatus).thenReturn(batteryStatus);
    when(
      () => mocks.band.automaticConnectBlocked,
    ).thenAnswer((_) => keyRejected);
    when(() => mocks.auth.readBattery()).thenAnswer((_) async {
      _failDevice();
      return 84;
    });
    when(() => mocks.auth.hasKey()).thenAnswer((_) async {
      _failDevice();
      return authKeySaved;
    });
    when(() => mocks.bandAlerts.alerts).thenReturn(Rx<BandAlertsState>(band));
    when(
      () => mocks.band.snapshot,
    ).thenReturn(Rx<BandSessionSnapshot>(session));
    when(
      () => mocks.band.connectPhase,
    ).thenReturn(Rx<BandConnectPhase?>(phase));
    when(() => mocks.sync.run).thenReturn(run);
    when(() => mocks.ai.settings).thenReturn(ai);
    when(() => mocks.ai.refreshSettings()).thenAnswer((_) async => ai.value!);
  }

  void _failDevice() {
    if (deviceFails) throw StateError('store unavailable');
  }
}
