import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/day_bundle.dart';
import 'package:heliolytics/data/models/ingest_result.dart';
import 'package:heliolytics/data/models/sync_coverage.dart';
import 'package:heliolytics/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/storage/upload_preferences_storage.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/endpoint_list/strap_endpoint_list.dart';
import 'package:heliolytics/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/data/services/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/data/services/strap/health_config/health_config_service.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_settings_service.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/data/services/strap/link/band_session.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/sync/cloud_sync_repository.dart';
import 'package:heliolytics/data/services/sync/pending_upload.dart';
import 'package:heliolytics/data/services/sync/pending_upload_store.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/data/services/sync/sync_trace.dart';
import 'package:heliolytics/data/services/sync/upload_network_gate.dart';
import 'package:heliolytics/modules/strap/controllers/strap_controller.dart';
import 'package:heliolytics/modules/sync_kinds/controllers/sync_kinds_controller.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';

import '../../../support/fake_band_radio.dart';
import '../../../support/fake_band_scanner.dart';
import '../../../support/haptics_support.dart';
import '../../../support/memory_settings.dart';
import '../../../support/memory_store.dart';
import '../../../support/test_server.dart';
import '../../today/today_test_support.dart' as today;
import '../strap_test_support.dart';

const _hr = 0x01;
const _snapshot = HealthConfigSnapshot(
  version: 1,
  spo2AllDay: false,
  sleepBreathing: null,
  spo2LowAlert: 0,
);

TypeFetchResult _result(List<int> raw) => (
  raw: Uint8List.fromList(raw),
  expected: raw.isEmpty ? 0 : 1,
  outcome: TypeFetchOutcome.complete,
  roundStart: null,
  roundSegments: const <SyncPageAnchor>[],
);

class _Link extends BandLink {
  _Link() : super((_) {}) {
    batteryPercent = 84;
  }

  bool ready = true;

  @override
  bool get isCommsReady => ready;

  @override
  Future<void> disconnect() async {
    ready = false;
    await super.disconnect();
  }

  @override
  Future<StrapEndpointList?> readEndpointList({
    Duration timeout = const Duration(seconds: 4),
  }) async => null;

  @override
  bool offersEndpoint(int endpoint) => false;

  @override
  Future<int> moduleVersion(int endpoint) async =>
      endpoint == sleepEndpoint ? 2 : 0;

  @override
  Future<bool> writeClock() async => true;

  @override
  Future<TypeFetchResult> fetchCode(
    int code,
    DateTime since, {
    required Duration timeLeft,
    void Function(DateTime cursor)? onCursor,
  }) async => code == _hr ? _result(const [1, 2, 3, 4]) : _result(const []);

  @override
  Future<TypeFetchResult> fetchExchange(
    int code,
    DateTime since, {
    required Duration timeLeft,
  }) => fetchCode(code, since, timeLeft: timeLeft);
}

class _Session extends BandSession {
  _Link? current;
  BandFailure? failure;

  @override
  BandLink? get link => current;

  @override
  bool get isReady => current?.isCommsReady ?? false;

  @override
  Future<BandConnectResult> connect({
    required String mac,
    required Uint8List authKey,
  }) async {
    final failed = failure;
    if (failed != null) return BandConnectFailed(failed);
    return BandConnected(current = _Link());
  }

  @override
  Future<void> disconnect() async {
    final old = current;
    current = null;
    await old?.disconnect();
  }
}

class _Uploads implements PendingUploadStore {
  List<PendingUpload> parts = const [];

  @override
  Future<List<PendingUpload>> load() async => List.of(parts);

  @override
  Future<void> save(List<PendingUpload> next) async => parts = List.of(next);

  @override
  Future<void> clear() async => parts = const [];
}

class _Repository implements CloudSyncRepository {
  final List<SyncUploadRequest> requests = [];
  final Completer<void> started = Completer<void>();
  Object? error;
  Completer<void>? gate;

  @override
  String get destination => 'integration';

  @override
  Future<IngestResult> uploadPayload(SyncUploadRequest request) async {
    requests.add(request);
    if (!started.isCompleted) started.complete();
    final waiting = gate;
    if (waiting != null) await waiting.future;
    final failed = error;
    if (failed != null) throw failed;
    return IngestResult(sessionId: request.sessionId, complete: true);
  }
}

class _Gate extends UploadNetworkGate {
  _Gate(this.hold) : super(preferences: UploadPreferencesStorage(testSettings));

  final UploadHold? hold;

  @override
  Future<UploadHold?> automaticHold() async => hold;

  @override
  Future<bool> isOffline() async => false;

  @override
  Future<bool> wifiOnlyHolds() async => false;
}

class _Rig {
  _Rig({UploadHold? hold, UploadNetworkGate? gate, FakeBandRadio? radio})
    : radio = radio ?? FakeBandRadio(radioState),
      repository = _Repository(),
      gate = gate ?? (hold == null ? null : _Gate(hold));

  static const radioState = BandRadioState.ready;

  final FakeBandRadio radio;
  final _Repository repository;
  final UploadNetworkGate? gate;

  final _Session session = _Session();
  final _Uploads uploads = _Uploads();
  late final AuthKeyStorage auth;
  late final BandSessionService band;
  late final SyncOrchestratorService sync;
  final List<String> traces = [];
  int _runs = 0;
  int coverageFetches = 0;
  DateTime now = DateTime.utc(2026, 12, 10, 9);

  Future<HealthConfigSnapshot> Function(BandLink link) reconcile = (_) async =>
      _snapshot;

  /// A readable empty backend unless a test scripts another answer; an
  /// unreadable coverage response fails the run (WP-2).
  Future<SyncCoverage> Function() coverage = () async =>
      const SyncCoverage(hasData: false, types: {});

  Future<void> start() async {
    auth = AuthKeyStorage(store: MemoryStore(), settings: testSettings);
    await auth.save('0102030405060708090a0b0c0d0e0f10');
    await auth.saveMac('AA:BB:CC:DD:EE:FF');
    band = BandSessionService(
      session: session,
      auth: auth,
      radio: radio,
      scanner: FakeBandScanner(),
    );
    sync = SyncOrchestratorService(
      band: band,
      auth: auth,
      reconcileWithinSession: (link) => reconcile(link),
      fetchCoverage: () {
        coverageFetches++;
        return coverage();
      },
      repository: () => repository,
      afterUpload: () async {},
      pendingStore: uploads,
      uploadGate: gate,
      now: () => now,
      delay: (_) async {},
      traceFactory: ({required trigger, String? link}) => SyncTrace(
        run: ++_runs,
        trigger: trigger,
        link: link,
        log: traces.add,
        now: () => now,
      ),
    );
  }
}

Future<SyncRunSnapshot> _nextEnded(SyncOrchestratorService sync) {
  final ended = Completer<SyncRunSnapshot>();
  final subscription = sync.run.listen((run) {
    if (run.hasEnded && !ended.isCompleted) ended.complete(run);
  });
  return ended.future.whenComplete(subscription.cancel);
}

Future<StrapController> _controller(_Rig rig) async {
  final health = MockHealth();
  when(
    () => health.state,
  ).thenReturn(Rx(healthPhase(StrapHealthConfigPhase.idle)));
  when(() => health.load()).thenAnswer((_) async {});
  when(() => health.setAllDay(any())).thenAnswer((_) async {});
  when(() => health.setLowAlert(any())).thenAnswer((_) async {});
  final permissions = MockSetupPermissions();
  when(
    () => permissions.nearbyStatus(),
  ).thenAnswer((_) async => SetupPermissionStatus.granted);
  final settings = MockSettings();
  when(
    () => settings.reading(any()),
  ).thenReturn(const StrapHealthNotReported());
  when(() => settings.choices(any())).thenReturn(const []);
  when(() => settings.refresh()).thenAnswer((_) async {});
  when(() => settings.group).thenReturn(Rxn());
  final detection = MockDetection();
  when(() => detection.enabled).thenReturn(Rxn<bool>());
  final controller = StrapController(
    band: rig.band,
    sync: rig.sync,
    health: health,
    auth: rig.auth,
    find: MockFind(),
    alarms: mockAlarms(),
    permissions: permissions,
    settings: settings,
    detection: detection,
    server: testServer(),
    now: () => rig.now,
  );
  controller.onInit();
  addTearDown(controller.onClose);
  await controller.loaded;
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    registerFallbackValue(const DayBundle());
    registerFallbackValue(StrapHealthSetting.interval);
  });
  tearDown(Get.reset);

  test('Sync now within 120 s of a success still checks the delta', () async {
    final rig = _Rig();
    await rig.start();
    final controller = await _controller(rig);

    await controller.syncNow();
    expect(rig.repository.requests, hasLength(1));
    final firstDone = rig.sync.lastSyncDone.value;
    expect(firstDone, isNotNull);

    rig.now = rig.now.add(const Duration(seconds: 30));
    final ended = _nextEnded(rig.sync);
    await controller.syncNow();
    await ended;

    expect(rig.repository.requests, hasLength(2));
    expect(controller.state, StrapPageState.uploadComplete);
    expect(
      rig.traces.where((line) => line.contains('trigger=manual')),
      hasLength(2),
    );
  });

  test(
    'a cold start with Bluetooth off says so and runs once when on',
    () async {
      final radio = FakeBandRadio(BandRadioState.off);
      final rig = _Rig(radio: radio);
      await rig.start();
      final controller = await _controller(rig);

      expect(controller.state, StrapPageState.bluetoothOff);
      expect(rig.repository.requests, isEmpty);

      final ended = _nextEnded(rig.sync);
      await controller.turnBluetoothOn();
      expect(rig.repository.requests, isEmpty);
      radio.emit(BandRadioState.ready);
      final run = await ended;

      expect(run.outcome, isA<SyncAccepted>());
      expect(rig.repository.requests, hasLength(1));
      expect(controller.bluetoothState.value, BandRadioState.ready);
      expect(controller.state, StrapPageState.uploadComplete);
    },
  );

  test('dismissing the Bluetooth request never starts the run', () async {
    final radio = FakeBandRadio(BandRadioState.off);
    final rig = _Rig(radio: radio);
    await rig.start();
    final controller = await _controller(rig);

    await controller.syncNow();
    rig.sync.cancelManualResume();
    radio.emit(BandRadioState.ready);
    await pumpEventQueue();

    expect(rig.repository.requests, isEmpty);
    expect(rig.coverageFetches, 0);
  });

  test('a rejected upload is explained and a retry clears it', () async {
    final rig = _Rig();
    await rig.start();
    final controller = await _controller(rig);
    rig.repository.error = const ApiException(
      type: ApiFailureType.clientError,
      path: '/api/ingest',
      statusCode: 422,
      message: 'invalid_catalog',
    );

    await controller.syncNow();

    final failed = controller.lastFailure!;
    expect(failed.requestRejected, isTrue);
    expect(failed.message, contains('rejected'));
    expect(controller.state, StrapPageState.syncError);

    rig.repository.error = null;
    final ended = _nextEnded(rig.sync);
    await controller.syncNow();
    await ended;

    expect(rig.sync.lastError.value, isNull);
    expect(controller.state, StrapPageState.uploadComplete);
    expect(controller.lastFailure, isNull);
  });

  test('a link loss is distinct and a retry recovers', () async {
    final rig = _Rig();
    await rig.start();
    final controller = await _controller(rig);
    rig.session.failure = BandFailure.unreachable;

    await controller.syncNow();

    final failed = controller.lastFailure!;
    expect(failed.message, contains('Could not connect'));
    expect(controller.state, StrapPageState.disconnected);
    expect(controller.outOfRange, isTrue);

    rig.session.failure = null;
    final ended = _nextEnded(rig.sync);
    await controller.syncNow();
    await ended;

    expect(controller.state, StrapPageState.uploadComplete);
    expect(rig.sync.lastError.value, isNull);
  });

  test('busy settings and a workout each read differently', () async {
    final rig = _Rig();
    await rig.start();
    final controller = await _controller(rig);
    rig.reconcile = (_) async => throw const HealthConfigError(
      'Settings unreadable',
      requiresReconnect: true,
    );

    await controller.syncNow();
    expect(controller.lastFailure!.cause, SyncFailureCause.strapSettings);
    expect(controller.state, StrapPageState.settingsFailed);

    rig.reconcile = (_) async => _snapshot;
    await rig.band.disconnect();
    rig.session.failure = BandFailure.workoutRunning;
    await controller.syncNow();
    expect(controller.lastFailure!.cause, SyncFailureCause.bandBusy);
    expect(controller.state, StrapPageState.strapBusy);

    rig.session.failure = null;
    final ended = _nextEnded(rig.sync);
    await controller.syncNow();
    await ended;
    expect(controller.state, StrapPageState.uploadComplete);
  });

  test('a held upload is explained and Sync now sends it', () async {
    final rig = _Rig(hold: UploadHold.afterSyncOff);
    await rig.start();
    await rig.auth.saveLastFetchAt(
      rig.now.subtract(const Duration(minutes: 16)),
    );
    final controller = await _controller(rig);

    await rig.sync.scheduleAutoConnect();
    await pumpEventQueue();

    final held = controller.lastFailure!;
    expect(held.held, isTrue);
    expect(held.message, contains('Upload after sync is off'));
    expect(controller.hasPendingUpload, isTrue);
    expect(controller.state, StrapPageState.uploadWaiting);

    final ended = _nextEnded(rig.sync);
    await controller.syncNow();
    await ended;

    expect(controller.hasPendingUpload, isFalse);
    expect(controller.state, StrapPageState.uploadComplete);
  });

  test('the Today route resumes one run when Bluetooth turns on', () async {
    final radio = FakeBandRadio(BandRadioState.off);
    final rig = _Rig(radio: radio);
    await rig.start();
    final fixture = today.TodayFixture()
      ..syncOverride = rig.sync
      ..bandOverride = rig.band
      ..authOverride = rig.auth
      ..bluetooth = BandRadioState.off;
    final controller = fixture.put();
    controller.onInit();
    addTearDown(controller.onClose);
    await controller.load();

    expect(controller.state, TodayPageState.bluetoothOff);

    final ended = _nextEnded(rig.sync);
    await controller.turnBluetoothOn();
    radio.emit(BandRadioState.ready);
    await ended;
    await pumpEventQueue();

    expect(rig.repository.requests, hasLength(1));
    expect(rig.sync.lastError.value, isNull);
    expect(controller.bluetoothPromptOpen.value, isFalse);
  });

  test(
    'Sync details retry joins the automatic run instead of competing',
    () async {
      final rig = _Rig();
      await rig.start();
      await rig.auth.saveLastFetchAt(
        rig.now.subtract(const Duration(minutes: 16)),
      );
      final kinds = SyncKindsController(sync: rig.sync);
      kinds.onInit();
      addTearDown(kinds.onClose);

      rig.repository.gate = Completer<void>();
      final automatic = rig.sync.scheduleAutoConnect();
      await rig.repository.started.future;
      final manual = kinds.retry();
      rig.repository.gate!.complete();
      await automatic;
      await manual;

      final starts = rig.traces
          .where((line) => line.contains('event=run_start'))
          .toList();
      expect(starts, hasLength(2));
      expect(starts[0], contains('trigger=automatic'));
      expect(starts[1], contains('trigger=manual'));
      expect(rig.repository.requests, hasLength(2));
      expect(rig.sync.lastError.value, isNull);
    },
  );

  test('joined manual requests feel one failure', () async {
    final felt = recordHaptics();
    final rig = _Rig();
    await rig.start();
    final controller = await _controller(rig);
    final kinds = SyncKindsController(sync: rig.sync);
    rig.repository
      ..gate = Completer<void>()
      ..error = const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/ingest',
        statusCode: 500,
      );

    final first = controller.syncNow();
    await rig.repository.started.future;
    // The same future, a second page, and the Bluetooth retry that wraps it.
    final joined = [controller.syncNow(), kinds.retry()];
    final bluetooth = controller.turnBluetoothOn();
    await pumpEventQueue();
    rig.repository.gate!.complete();
    await Future.wait([first, ...joined, bluetooth]);

    expect(
      rig.traces.where((line) => line.contains('event=run_start')),
      hasLength(1),
    );
    expect(felt, [failureTick]);

    await controller.syncNow();
    expect(felt, [failureTick, failureTick], reason: 'a new run');

    await controller.retryUpload();
    expect(controller.lastFailure, isNotNull);
    expect(felt, hasLength(2), reason: 'an upload-only retry');
  });

  test('an automatic sync that fails is silent', () async {
    final felt = recordHaptics();
    final rig = _Rig();
    await rig.start();
    await rig.auth.saveLastFetchAt(
      rig.now.subtract(const Duration(minutes: 16)),
    );
    final controller = await _controller(rig);
    rig.session.failure = BandFailure.unreachable;

    await rig.sync.scheduleAutoConnect();
    await pumpEventQueue();

    expect(controller.lastFailure, isNotNull);
    expect(felt, isEmpty);
  });

  test('concurrent taps share one run', () async {
    final rig = _Rig();
    await rig.start();
    final controller = await _controller(rig);
    rig.repository.gate = Completer<void>();

    final first = controller.syncNow();
    await rig.repository.started.future;
    final second = controller.syncNow();
    rig.repository.gate!.complete();
    await Future.wait([first, second]);

    expect(rig.repository.requests, hasLength(1));
    expect(
      rig.traces.where((line) => line.contains('event=run_start')),
      hasLength(1),
    );
  });
}
