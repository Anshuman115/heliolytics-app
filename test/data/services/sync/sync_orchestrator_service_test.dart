import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:talker/talker.dart' show LogLevel;
import 'package:heliolytics/data/models/ingest_result.dart';
import 'package:heliolytics/data/models/sync_coverage.dart';
import 'package:heliolytics/core/logging/log_record.dart';
import 'package:heliolytics/core/logging/log_summary.dart';
import 'package:heliolytics/core/utils/error_messages.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/storage/sync_clocks_storage.dart';
import 'package:heliolytics/data/services/storage/sync_kinds_storage.dart';
import 'package:heliolytics/data/services/storage/upload_preferences_storage.dart';
import 'package:heliolytics/data/services/storage/upload_retry_storage.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/data/services/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/data/services/strap/health_config/health_config_service.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/data/services/strap/link/band_session.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/link/strap_yielder.dart';
import 'package:heliolytics/data/services/sync/cloud_sync_repository.dart';
import 'package:heliolytics/data/services/sync/ingest_request_encoder.dart';
import 'package:heliolytics/data/services/sync/pending_upload.dart';
import 'package:heliolytics/data/services/sync/pending_upload_store.dart';
import 'package:heliolytics/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/data/services/sync/sync_service.dart';
import 'package:heliolytics/data/services/sync/sync_trace.dart';
import 'package:heliolytics/data/services/sync/sync_window.dart';
import 'package:heliolytics/data/services/sync/upload_network_gate.dart';
import 'package:heliolytics/modules/sync_kinds/controllers/sync_kinds_controller.dart';

import '../../../support/memory_store.dart';
import '../../../support/fake_band_radio.dart';
import '../../../support/fake_band_scanner.dart';
import '../../../support/memory_settings.dart';
import '../../../support/test_server.dart';

const _hr = 0x01;
const _stress = 0x13;
const _rawOnly = 0x26;
const _hrKey = '0x01';
const _stressKey = '0x13';

TypeFetchResult _result(
  List<int> raw, {
  TypeFetchOutcome outcome = TypeFetchOutcome.complete,
}) => (
  raw: Uint8List.fromList(raw),
  expected: raw.isEmpty ? 0 : 1,
  outcome: outcome,
  roundStart: null,
  roundSegments: const <SyncPageAnchor>[],
);

Map<int, TypeFetchResult> _oneSession([List<int> raw = const [1, 2, 3, 4]]) => {
  _hr: _result(raw),
};

Map<int, TypeFetchResult> _everyType(TypeFetchOutcome outcome) => {
  for (final type in productionRecordTypes)
    type.code: _result(const [], outcome: outcome),
};

class _FetchLink extends BandLink {
  _FetchLink(this.results) : super((_) {}) {
    batteryPercent = 87;
  }

  final Map<int, TypeFetchResult> results;
  final Map<int, DateTime> sinceByCode = {};
  final Set<int> throwOn = {};
  Uint8List? endpointListReply;
  int endpointListReads = 0;
  int clockWrites = 0;
  bool fetched = false;
  void Function()? onClockWrite;
  void Function(int code)? onFetch;

  /// Holds the fetch at its first type until completed, so a test can cancel
  /// the run from under it.
  Future<void>? fetchGate;

  /// Where each round of a type starts, as a share of its window up to
  /// [roundClock]; [onRound] runs after each one is reported.
  final Map<int, List<double>> roundShares = {};
  DateTime Function()? roundClock;
  void Function()? onRound;
  bool ready = true;

  /// Bytes of each accepted page, reported through the link's page callback
  /// before the type returns.
  final Map<int, List<int>> pagesByCode = {};

  /// Types whose read drops after its scripted pages.
  final Set<int> disconnectAfterPages = {};

  /// A scripted single exchange for the workout pair, by code and cursor.
  Future<TypeFetchResult> Function(int code, DateTime since)? exchange;

  @override
  bool get isCommsReady => ready;

  @override
  Future<void> disconnect() async {
    ready = false;
    await super.disconnect();
  }

  @override
  Future<Uint8List?> awaitEndpointPayload(
    int endpoint, {
    Duration timeout = const Duration(seconds: 4),
  }) async {
    // Only the endpoint list query is scripted; a history version reply is
    // absent, so the advertised types stay unknown.
    if (endpoint != 0x0000) return null;
    endpointListReads++;
    return endpointListReply;
  }

  @override
  Future<void> sendEndpointPayload(
    int endpoint,
    List<int> payload, {
    bool encrypt = false,
  }) async {}

  /// Readiness job replies by opcode; null means the strap has no module.
  Map<int, List<int>>? readiness;

  @override
  bool offersEndpoint(int endpoint) => readiness != null;

  @override
  Future<ChannelJobResult> runChannelJob(
    int endpoint,
    int op,
    DateTime since,
  ) async => (
    reply: Uint8List.fromList(readiness![op] ?? [op + 1, 2, 0]),
    outcome: TypeFetchOutcome.complete,
  );

  @override
  Future<int> moduleVersion(int endpoint) async =>
      endpoint == sleepEndpoint ? 2 : 0;

  @override
  Future<bool> writeClock() async {
    clockWrites++;
    onClockWrite?.call();
    return true;
  }

  @override
  Future<TypeFetchResult> fetchCode(
    int code,
    DateTime since, {
    required Duration timeLeft,
    void Function(DateTime cursor)? onCursor,
  }) async {
    sinceByCode[code] = since;
    onFetch?.call(code);
    final gate = fetchGate;
    if (gate != null) await gate;
    if (!ready) throw const BandLinkDisconnectedException();
    for (final share in roundShares[code] ?? const <double>[]) {
      onCursor?.call(since.add(roundClock!().difference(since) * share));
      onRound?.call();
    }
    final pages = pagesByCode[code];
    if (pages != null) {
      for (var index = 0; index < pages.length; index++) {
        onPageAccepted?.call(code, index + 1, pages[index]);
      }
    }
    if (disconnectAfterPages.contains(code)) {
      throw const BandLinkDisconnectedException();
    }
    if (throwOn.contains(code)) throw StateError('code $code failed');
    fetched = true;
    return results[code] ?? _result(const []);
  }

  @override
  Future<TypeFetchResult> fetchExchange(
    int code,
    DateTime since, {
    required Duration timeLeft,
  }) async {
    final scripted = exchange;
    if (scripted == null) return fetchCode(code, since, timeLeft: timeLeft);
    final result = await scripted(code, since);
    // A scripted exchange reports its page the way the engine does.
    if (result.raw.isNotEmpty) {
      onPageAccepted?.call(code, 1, result.raw.length);
    }
    return result;
  }
}

class _FakeSession extends BandSession {
  int connects = 0;
  BandFailure? failure;
  Completer<void>? connectStarted;
  Completer<void>? connectGate;
  Map<int, TypeFetchResult> results = _oneSession();
  Set<int> throwOn = {};
  Map<int, List<int>>? readiness;
  Uint8List? endpointListReply;
  void Function(_FetchLink link)? onLink;
  _FetchLink? current;

  @override
  BandLink? get link => current;

  @override
  bool get isReady => current?.isCommsReady ?? false;

  @override
  Future<BandConnectResult> connect({
    required String mac,
    required Uint8List authKey,
  }) async {
    connects++;
    if (connectStarted != null && !connectStarted!.isCompleted) {
      connectStarted!.complete();
    }
    final gate = connectGate;
    if (gate != null) await gate.future;
    final f = failure;
    if (f != null) return BandConnectFailed(f);
    final link = current = _FetchLink(results)
      ..throwOn.addAll(throwOn)
      ..endpointListReply = endpointListReply
      ..readiness = readiness;
    onLink?.call(link);
    return BandConnected(link);
  }

  @override
  Future<void> disconnect() async {
    final old = current;
    current = null;
    await old?.disconnect();
  }
}

typedef _Responder = FutureOr<IngestResult> Function(SyncUploadRequest);

/// Always the middle of the jitter range, so a backoff is exactly its base.
class _MidRandom implements math.Random {
  @override
  bool nextBool() => true;

  @override
  double nextDouble() => 0.5;

  @override
  int nextInt(int max) => 0;
}

/// A radio whose adapter read waits for [gate] while one is set, so a test
/// can start another run in the gap a manual request leaves open.
class _GatedRadio extends FakeBandRadio {
  _GatedRadio(super.state);

  Completer<void>? gate;
  Completer<void>? reading;

  /// The state turning the radio on leaves behind; null leaves it as it is.
  BandRadioState? afterTurnOn;

  @override
  Future<BandRadioState> adapterState() async {
    final waiting = gate;
    if (waiting == null) return super.adapterState();
    reading?.complete();
    await waiting.future;
    return super.adapterState();
  }

  @override
  Future<void> turnOn() async {
    await super.turnOn();
    final next = afterTurnOn;
    if (next != null) state = next;
  }
}

class _FakeRepository implements CloudSyncRepository {
  final List<SyncUploadRequest> requests = [];
  final Completer<void> started = Completer<void>();
  String destinationId = 'dest-a';
  Object? error;
  Completer<void>? gate;
  void Function()? onSend;
  _Responder respond = (request) =>
      IngestResult(sessionId: request.sessionId, complete: true);

  @override
  String get destination => destinationId;

  @override
  Future<IngestResult> uploadPayload(SyncUploadRequest request) async {
    requests.add(request);
    onSend?.call();
    if (!started.isCompleted) started.complete();
    final waiting = gate;
    if (waiting != null) await waiting.future;
    final failure = error;
    if (failure != null) throw failure;
    return respond(request);
  }
}

const _snapshot = HealthConfigSnapshot(
  version: 1,
  spo2AllDay: false,
  sleepBreathing: null,
  spo2LowAlert: 0,
);

class _Harness {
  _Harness({AuthKeyStorage? auth, this.encoder, this.memoryUploads})
    : auth =
          auth ?? AuthKeyStorage(store: MemoryStore(), settings: testSettings);

  final IngestRequestEncoder? encoder;

  /// Keeps the saved upload in memory instead of files, so a test under
  /// fake_async never waits on real file IO.
  final _MemoryPendingStore? memoryUploads;

  /// The saved upload lives in files under [folder] and a record in
  /// [metadata], so [restart] finds it as the app would after a kill.
  final MemoryStore metadata = MemoryStore();
  late final Directory folder;
  late PendingUploadStore store;

  /// Replaces the fake repository, e.g. with a real [SyncService].
  CloudSyncRepository? repositoryOverride;
  late SyncOrchestratorService service;
  late final BandSessionService band;
  final _FakeSession session = _FakeSession();
  final AuthKeyStorage auth;
  final _FakeRepository repository = _FakeRepository();
  final List<SyncRunSnapshot> snapshots = [];
  final List<String> traceLines = [];
  int _traceRuns = 0;
  int afterUploads = 0;
  Object? afterUploadError;
  int coverageFetches = 0;
  DateTime now = DateTime.utc(2026, 12, 10, 9);

  /// The upload choices and connection the sync asks; null sends always.
  UploadNetworkGate? uploadGate;

  /// Band alerts that pause for a sync; null when the app has none.
  StrapYielder? alerts;
  Future<HealthConfigSnapshot> Function(BandLink link) reconcile = (_) async =>
      _snapshot;
  /// A readable empty backend unless a test scripts another answer. An
  /// unreadable response now fails the run, so it must be explicit.
  Future<SyncCoverage> Function() coverage = () async =>
      const SyncCoverage(hasData: false, types: {});

  _FetchLink get link => session.current!;

  SyncOrchestratorService build() => SyncOrchestratorService(
    band: band,
    auth: auth,
    reconcileWithinSession: (link) => reconcile(link),
    fetchCoverage: () {
      coverageFetches++;
      return coverage();
    },
    repository: () => repositoryOverride ?? repository,
    afterUpload: () async {
      final error = afterUploadError;
      if (error != null) throw error;
      afterUploads++;
    },
    pendingStore: store,
    kindsStorage: SyncKindsStorage(testSettings),
    clocksStorage: SyncClocksStorage(testSettings),
    retryStorage: UploadRetryStorage(testSettings),
    encoder: encoder,
    uploadGate: uploadGate,
    alerts: alerts,
    now: () => now,
    delay: (_) async {},
    random: _MidRandom(),
    traceFactory: ({required trigger, String? link}) => SyncTrace(
      run: ++_traceRuns,
      trigger: trigger,
      link: link,
      log: traceLines.add,
      now: () => now,
    ),
  );

  /// The app stopped and started again: new services over the same storage.
  SyncOrchestratorService restart() {
    store = _newStore();
    return service = build();
  }

  PendingUploadStore _newStore() =>
      memoryUploads ??
      FilePendingUploadStore(
        metadata: metadata,
        baseDirectory: () async => folder,
      );
}

class _ThrowingStore implements PendingUploadStore {
  @override
  Future<List<PendingUpload>> load() async => const [];

  @override
  Future<void> save(List<PendingUpload> parts) async =>
      throw StateError('disk full');

  @override
  Future<void> clear() async {}
}

class _MemoryPendingStore implements PendingUploadStore {
  List<PendingUpload> parts = const [];

  @override
  Future<List<PendingUpload>> load() async => List.of(parts);

  @override
  Future<void> save(List<PendingUpload> next) async => parts = List.of(next);

  @override
  Future<void> clear() async => parts = const [];
}

Future<_Harness> _harness({
  bool paired = true,
  AuthKeyStorage? auth,
  IngestRequestEncoder? encoder,
  bool memoryUploads = false,
  PendingUploadStore? pendingStore,
  BandRadio? radio,
}) async {
  final h = _Harness(
    auth: auth,
    encoder: encoder,
    memoryUploads: memoryUploads ? _MemoryPendingStore() : null,
  );
  if (paired) {
    await h.auth.save('0102030405060708090a0b0c0d0e0f10');
    await h.auth.saveMac('AA:BB:CC:DD:EE:FF');
  }
  h.band = BandSessionService(
    session: h.session,
    auth: h.auth,
    radio: radio ?? FakeBandRadio(),
    scanner: FakeBandScanner(),
  );
  h.folder = Directory.systemTemp.createTempSync('sync_orchestrator_test');
  addTearDown(() => h.folder.deleteSync(recursive: true));
  h.store = pendingStore ?? h._newStore();
  h.service = h.build();
  return h;
}

BandSessionOp _op(_Harness h) => h.band.snapshot.value.activeOp;

/// Band alerts holding the strap, which step aside for a sync like the real
/// service: release the lease, run the sync, take the lease again.
class _FakeAlerts implements StrapYielder {
  _FakeAlerts(this.band);

  final BandSessionService band;
  BandLease? lease;
  bool inCall = false;
  int pauses = 0;

  Future<void> hold() async =>
      lease = await band.open(BandSessionOp.bandAlerts);

  @override
  bool get canYieldNow => !inCall;

  @override
  Future<T> yieldFor<T>(Future<T> Function() op) async {
    final held = lease;
    if (held == null) return op();
    pauses++;
    held.release();
    lease = null;
    try {
      return await op();
    } finally {
      await hold();
    }
  }
}

Future<(_Harness, _FakeAlerts)> _harnessWithAlerts() async {
  final h = await _harness();
  final alerts = _FakeAlerts(h.band);
  await alerts.hold();
  h.alerts = alerts;
  h.service = h.build();
  return (h, alerts);
}

Uint8List endpointReply(List<int> endpoints) => Uint8List.fromList([
  0x04,
  endpoints.length,
  0x00,
  for (final endpoint in endpoints) ...[endpoint & 0xff, endpoint >> 8, 0x00],
]);

String _bodyText(Uint8List body) => latin1.decode(body, allowInvalid: true);

void main() {
  test(
    'manual sync uploads the session and stores battery and fetch time',
    () async {
      final h = await _harness();
      BandSessionOp? opDuringUpload;
      var phaseDuringUpload = SyncPhase.idle;
      h.repository.onSend = () {
        opDuringUpload = _op(h);
        phaseDuringUpload = h.service.run.value.phase;
      };

      final outcome = await h.service.connect();

      expect(outcome, isA<SyncAccepted>());
      expect((outcome as SyncAccepted).partial, isFalse);
      expect(h.repository.requests, hasLength(1));
      expect(h.repository.requests.single.sessionId, isNotEmpty);
      expect(
        h.repository.requests.single.contentType,
        contains('multipart/form-data'),
      );
      expect(
        _bodyText(h.repository.requests.single.body),
        contains('0x01_raw.bin'),
      );
      expect(opDuringUpload, BandSessionOp.none);
      expect(phaseDuringUpload, SyncPhase.uploading);
      expect(await h.auth.readBattery(), 87);
      expect(await h.auth.readLastFetchAt(), h.now);
      expect(h.afterUploads, 1);
      expect(h.service.lastError.value, isNull);
      expect(h.service.run.value.phase, SyncPhase.idle);
      expect(h.service.run.value.outcome, same(outcome));
      expect(_op(h), BandSessionOp.none);
      expect(h.band.snapshot.value.isConnected, isTrue);
      expect(h.link.ready, isTrue);
    },
  );

  test('a run trace names its trigger, phases, kind and receipt', () async {
    final h = await _harness();

    await h.service.connect();

    final lines = h.traceLines;
    expect(lines, isNotEmpty);
    expect(lines.first, contains('event=run_start'));
    expect(lines.first, contains('trigger=manual'));
    expect(lines.first, contains('link=disconnected'));
    expect(lines.first, contains('lease=none'));
    expect(lines, contains(contains('event=phase_start')));
    expect(lines, contains(contains('phase=fetching')));
    final heart = lines.firstWhere((line) => line.contains('kind=0x01'));
    expect(heart, contains('bytes=4'));
    expect(heart, contains('outcome=complete'));
    expect(heart, matches(RegExp(r'from=\S+ to=\S+')));
    expect(heart, matches(RegExp(r'elapsed_ms=\d+')));
    final workout = lines.firstWhere((line) => line.contains('kind=0x05'));
    expect(
      workout,
      contains('shared_elapsed=true'),
      reason: 'the pair lines carry one shared job duration',
    );
    final receipt = lines.firstWhere(
      (line) => line.contains('event=part_receipt'),
    );
    expect(receipt, contains('receipt=accepted'));
    expect(lines.last, contains('event=run_end'));
    expect(lines.last, contains('outcome=accepted'));
    expect(lines.last, contains('partial=false'));
    expect(lines.last, contains('link=connected'));
    expect(
      lines.every((line) => line.startsWith('sync run=1 ')),
      isTrue,
      reason: 'one non-identifying run reference for the whole run',
    );
    expect(
      lines.any((line) => line.contains('AA:BB')),
      isFalse,
      reason: 'no strap address in the trace',
    );
    expect(
      lines.any(
        (line) => line.contains(h.repository.requests.single.sessionId),
      ),
      isFalse,
      reason: 'no upload session id in the trace',
    );
  });

  test(
    'a list without 0x0048 or 0x0049 still asks every record type',
    () async {
      final h = await _harness();
      h.session.endpointListReply = endpointReply([
        0x0028,
        0x0022,
        0x0032,
        0x004b,
      ]);

      await h.service.connect();

      expect(h.link.endpointListReads, 1);
      expect(
        h.link.sinceByCode.keys,
        unorderedEquals(
          productionRecordTypes
              .map((type) => type.code)
              // 0x06 is requested with 0x05 for each workout, so an empty
              // summary page never asks for it on its own.
              .where((code) => code != 0x06),
        ),
      );
    },
  );

  test('a run reports fetch progress then upload progress', () async {
    final h = await _harness();
    final fetchProgress = <int>[];
    DateTime? startedAtFetch;
    h.session.onLink = (link) => link.onFetch = (code) {
      fetchProgress.add(h.service.run.value.progressPct);
      startedAtFetch ??= h.service.run.value.startedAt;
    };
    int? uploadProgress;
    var uploadPhase = false;
    var uploadShowedRead = true;
    h.repository.onSend = () {
      final run = h.service.run.value;
      uploadProgress = run.progressPct;
      uploadPhase = run.isUploading;
      uploadShowedRead = run.kind != null || run.pages != 0;
    };

    await h.service.connect();

    expect(fetchProgress, isNotEmpty);
    expect(fetchProgress.every((pct) => pct >= 0 && pct < 80), isTrue);
    expect(startedAtFetch, h.now);
    expect(uploadProgress, 80);
    expect(uploadPhase, isTrue, reason: 'the upload is its own phase');
    expect(uploadShowedRead, isFalse, reason: 'the read is not drawn as upload');
  });

  test(
    'rounds inside a type move the fetch progress up to 80 at most',
    () async {
      final h = await _harness();
      final seen = <int>[];
      h.session.onLink = (link) {
        link.roundClock = () => h.now;
        link.roundShares[0x01] = [0, 1, 0.25];
        link.onRound = () => seen.add(h.service.run.value.progressPct);
      };

      await h.service.connect();

      expect(seen, hasLength(3));
      expect(seen[1], greaterThan(seen[0]), reason: 'a round moves the bar');
      expect(seen[2], seen[1], reason: 'a cursor that goes back keeps the bar');
      expect(seen.every((pct) => pct < 80), isTrue);
    },
  );

  test(
    'a long workout pair reports each confirmed page of both codes',
    () async {
      final h = await _harness();
      var summaries = 0;
      final pageBytes = <int>[];
      h.session.onLink = (link) {
        link.exchange = (code, since) async {
          if (code == 0x05) {
            summaries++;
            if (summaries > 2) return _result(const []);
            final raw = _workoutSummary(
              since.add(const Duration(minutes: 6)),
            );
            pageBytes.add(raw.length);
            return (
              raw: raw,
              expected: 1,
              outcome: TypeFetchOutcome.complete,
              roundStart: since,
              roundSegments: const <SyncPageAnchor>[],
            );
          }
          final raw = _workoutDetail(since.add(const Duration(minutes: 6)));
          pageBytes.add(raw.length);
          return (
            raw: raw,
            expected: 1,
            outcome: TypeFetchOutcome.complete,
            roundStart: since,
            roundSegments: const <SyncPageAnchor>[],
          );
        };
      };
      final seen = <SyncRunSnapshot>[];
      h.service.run.listen(seen.add);

      final outcome = await h.service.connect();

      expect(outcome, isA<SyncAccepted>());
      final workouts = <SyncRunSnapshot>[];
      for (final run in seen) {
        if (run.kind != SyncKind.workouts || run.pages == 0) continue;
        // A percentage update repeats the same confirmed units; keep one.
        if (workouts.isEmpty || workouts.last.pages != run.pages) {
          workouts.add(run);
        }
      }
      expect(
        workouts.map((run) => run.pages),
        [1, 2, 3, 4],
        reason: 'summary and detail pages both count for workouts',
      );
      expect(workouts.every((run) => run.kindTotal == 16), isTrue);
      expect(workouts.every((run) => run.kindPosition > 0), isTrue);
      var confirmed = 0;
      final expectedBytes = [
        for (final bytes in pageBytes) confirmed += bytes,
      ];
      expect(workouts.map((run) => run.bytes).toList(), expectedBytes);
      expect(
        seen
            .where((run) => run.phase == SyncPhase.fetching)
            .every((run) => run.progressPct < 100),
        isTrue,
        reason: 'the fetch never claims a finished run',
      );
      expect(seen.last.kind, isNull);
      expect(seen.last.pages, 0);
    },
  );

  test('an empty delta finishes every kind without invented pages', () async {
    final h = await _harness();
    h.session.results = {};
    final seen = <SyncRunSnapshot>[];
    h.service.run.listen(seen.add);

    final outcome = await h.service.connect();

    expect(outcome, isA<SyncNothingNew>());
    expect(seen.every((run) => run.pages == 0 && run.bytes == 0), isTrue);
    expect(seen.any((run) => run.progressPct >= 100), isFalse);
    expect(h.service.kinds.value.doneCount, SyncKind.values.length);
    expect(h.service.kinds.value.position, SyncKind.values.length);
  });

  test(
    'a dropped paged read ends actionable and Retry starts a new clock',
    () async {
      final h = await _harness();
      h.session.onLink = (link) {
        link.pagesByCode[0x01] = [512, 512];
        link.disconnectAfterPages.add(0x01);
      };
      final seen = <SyncRunSnapshot>[];
      h.service.run.listen(seen.add);

      final dropped = await h.service.manualSync();

      expect((dropped as SyncFailed).cause, SyncFailureCause.linkDropped);
      expect(h.service.run.value.kind, isNull);
      expect(h.service.run.value.pages, 0);
      expect(
        h.service.kinds.value.entryOf(SyncKind.activity).status,
        SyncKindStatus.failed,
      );
      expect(seen.any((run) => run.pages == 2), isTrue);

      h.now = h.now.add(const Duration(minutes: 1));
      h.link.disconnectAfterPages.clear();
      h.link.pagesByCode.clear();
      seen.clear();

      final retried = await h.service.manualSync();

      expect(retried, isNot(isA<SyncFailed>()));
      final start = seen.firstWhere((run) => run.isRunning);
      expect(start.phase, SyncPhase.connecting);
      expect(start.startedAt, h.now, reason: 'a retry starts a new clock');
      expect(start.kind, isNull, reason: 'stale kind is cleared');
      expect(start.pages, 0, reason: 'stale pages are cleared');
      expect(
        h.service.kinds.value.entryOf(SyncKind.activity).status,
        SyncKindStatus.done,
      );
    },
  );

  test('a missing endpoint list asks every type', () async {
    final h = await _harness();

    await h.service.connect();

    expect(h.link.endpointListReads, 1);
    expect(h.link.sinceByCode.keys, containsAll([0x01, 0x48, 0x49]));
  });

  test('the endpoint list is read once per connection', () async {
    final h = await _harness();
    h.session.endpointListReply = endpointReply([0x0048, 0x0049]);

    await h.service.connect();
    await h.service.connect();

    expect(h.session.connects, 1, reason: 'second sync reuses the link');
    expect(h.link.endpointListReads, 1);
    expect(h.repository.requests, hasLength(2));
  });

  test(
    'a finished sync writes the strap clock once, after the fetch, on the lease',
    () async {
      final h = await _harness();
      BandSessionOp? opAtWrite;
      var fetchedAtWrite = false;
      h.session.onLink = (link) => link.onClockWrite = () {
        opAtWrite = _op(h);
        fetchedAtWrite = link.fetched;
      };

      final outcome = await h.service.connect();

      expect(outcome, isA<SyncAccepted>());
      expect(h.link.clockWrites, 1);
      expect(fetchedAtWrite, isTrue);
      expect(opAtWrite, BandSessionOp.sync);
    },
  );

  test(
    'a held strap blocks the sync with the holder-specific message',
    () async {
      final h = await _harness();

      final live = await h.band.open(BandSessionOp.liveHr);
      await h.service.connect();
      expect(h.service.lastError.value, 'Stop live HR before syncing');
      live.release();

      final alerts = await h.band.open(BandSessionOp.bandAlerts);
      await h.service.connect();
      expect(h.service.lastError.value, 'Strap busy (band alerts)');
      alerts.release();

      expect(h.repository.requests, isEmpty);
    },
  );

  test(
    'a sync pauses band alerts for the fetch and hands the strap back',
    () async {
      final (h, alerts) = await _harnessWithAlerts();

      await h.service.connect();

      expect(h.service.lastError.value, isNull);
      expect(h.repository.requests, hasLength(1));
      expect(alerts.pauses, 1);
      expect(_op(h), BandSessionOp.bandAlerts);
    },
  );

  test('a sync waits for a running health settings read', () async {
    final h = await _harness();
    final parked = Completer<void>();
    final read = h.band.withLink(
      BandSessionOp.strapConfig,
      (_) => parked.future,
    );
    await Future<void>.delayed(Duration.zero);
    expect(_op(h), BandSessionOp.strapConfig);
    final connectsBefore = h.session.connects;

    final sync = h.service.connect();
    await Future<void>.delayed(Duration.zero);
    expect(h.session.connects, connectsBefore);
    expect(h.link.fetched, isFalse);

    parked.complete();
    final outcome = await sync;

    expect(outcome, isA<SyncAccepted>());
    expect(h.link.fetched, isTrue);
    expect(h.repository.requests, hasLength(1));
    expect(h.service.lastError.value, isNull);
    await read;
  });

  test(
    'a second sync while one runs is refused; the first still uploads',
    () async {
      final h = await _harness();
      final gate = Completer<void>();
      h.reconcile = (_) async {
        await gate.future;
        return _snapshot;
      };

      final first = h.service.connect();
      await Future<void>.delayed(Duration.zero);
      final second = await h.service.connect();

      expect(
        (second as SyncFailed).message,
        'Wait for the current sync operation to finish',
      );

      gate.complete();
      expect(await first, isA<SyncAccepted>());

      expect(h.coverageFetches, 1);
      expect(h.repository.requests, hasLength(1));
      expect(h.service.lastError.value, isNull);
    },
  );

  test(
    'strap drop mid-fetch fails the run without storing a fetch time',
    () async {
      final h = await _harness();
      h.session.results = _everyType(TypeFetchOutcome.disconnected);

      final outcome = await h.service.connect();

      expect(
        (outcome as SyncFailed).message,
        'Strap disconnected during sync. Reconnect and retry.',
      );
      expect(await h.auth.readLastFetchAt(), isNull);
      expect(h.repository.requests, isEmpty);
      expect(_op(h), BandSessionOp.none);
      expect(
        h.traceLines.where((line) => line.contains('event=part_receipt')),
        isEmpty,
        reason: 'nothing was sent after the fetch stopped',
      );
      expect(h.traceLines.last, contains('reason=link_dropped'));
    },
  );

  test('an empty fetch is nothing new, with no upload receipt', () async {
    final h = await _harness();
    h.session.results = _everyType(TypeFetchOutcome.complete);

    final outcome = await h.service.connect();

    expect(outcome, isA<SyncNothingNew>());
    expect(h.traceLines.last, contains('outcome=nothing_new'));
    expect(
      h.traceLines.where((line) => line.contains('part_receipt')),
      isEmpty,
    );
  });

  test('a local save failure traces local_save, with no upload', () async {
    final h = await _harness(pendingStore: _ThrowingStore());

    final outcome = await h.service.connect();

    expect(outcome, isA<SyncFailed>());
    expect((outcome as SyncFailed).message, contains('could not be saved'));
    expect(h.traceLines.last, contains('reason=local_save'));
    expect(
      h.traceLines.where((line) => line.contains('part_receipt')),
      isEmpty,
    );
  });

  test('a measured failure before upload traces its category', () async {
    final h = await _harness();
    h.session.results = _everyType(TypeFetchOutcome.failed);

    final outcome = await h.service.connect();

    expect(outcome, isA<SyncFailed>());
    expect(h.traceLines.last, contains('outcome=failed'));
    expect(h.traceLines.last, contains('reason=no_data'));
    expect(
      h.traceLines.where((line) => line.contains('part_receipt')),
      isEmpty,
    );
  });

  group('readiness replies', () {
    List<int> score(int value) => [
      0x09, 0, 1, 0x80, 0x5d, 0x2b, 0x6a, ...List.filled(39, 0), value,
    ];

    /// A strap with a score and nothing else, against a server that keeps
    /// the cursor of what it accepted.
    Future<_Harness> scored() async {
      final h = await _harness();
      h.session.results = {};
      h.session.readiness = {0x08: score(91)};
      var held = false;
      h.coverage = () async => SyncCoverage(
        hasData: held,
        types: {for (final code in SyncCoverage.measuredTypeCodes) code: null},
        cursors: held ? {readinessScorePart: h.now} : const {},
      );
      h.repository.respond = (request) {
        held = true;
        return IngestResult(sessionId: request.sessionId, complete: true);
      };
      return h;
    }

    String body(_Harness h) => latin1.decode(h.repository.requests.last.body);

    test('the confirmed reply is not sent twice', () async {
      final h = await scored();

      await h.service.connect();
      final second = await h.service.connect();

      expect(second, isA<SyncNothingNew>());
      expect(h.repository.requests, hasLength(1));
      expect(body(h), contains('ch0049_08_raw.bin'));
    });

    test('a score changed the same day is sent', () async {
      final h = await scored();
      await h.service.connect();
      h.session.readiness![0x08] = score(74);

      await h.service.connect();

      expect(h.repository.requests, hasLength(2));
      expect(body(h), contains('ch0049_08_raw.bin'));
    });

    test('an emptied server gets the reply again', () async {
      final h = await scored();
      await h.service.connect();
      h.coverage = () async =>
          const SyncCoverage(hasData: false, types: {});

      await h.service.connect();

      expect(h.repository.requests, hasLength(2));
      expect(body(h), contains('ch0049_08_raw.bin'));
    });

    test('another server gets the reply', () async {
      final h = await scored();
      await h.service.connect();
      h.repository.destinationId = 'dest-b';

      await h.service.connect();

      expect(h.repository.requests, hasLength(2));
    });

    test('a reply whose upload failed is sent again', () async {
      final h = await scored();
      h.repository.error = const ApiException(
        type: ApiFailureType.clientError,
        path: '/api/ingest',
        statusCode: 400,
      );
      await h.service.connect();
      h.repository.error = null;

      await h.service.connect();

      expect(h.repository.requests, hasLength(2));
      expect(body(h), contains('ch0049_08_raw.bin'));
    });

    test('a reply without records is not sent on its own', () async {
      final h = await scored();
      h.session.readiness = const {};

      final outcome = await h.service.connect();

      expect(outcome, isA<SyncNothingNew>());
      expect(h.repository.requests, isEmpty);
    });
  });

  group('run outcomes', () {
    test(
      'one failed type and one valid type upload only the valid bytes',
      () async {
        final h = await _harness();
        h.session.results = {
          _hr: _result(const [1, 2, 3, 4]),
          _stress: _result(const [], outcome: TypeFetchOutcome.badPage),
        };

        final outcome = await h.service.connect();

        expect(outcome, isA<SyncAccepted>());
        final accepted = outcome as SyncAccepted;
        expect(accepted.partial, isTrue);
        expect(accepted.missingTypes[_stressKey], TypeFetchOutcome.badPage);
        expect(h.repository.requests, hasLength(1));
        expect(
          h.traceLines.firstWhere(
            (line) => line.contains('event=part_receipt'),
          ),
          contains('receipt=partial'),
        );
        expect(h.traceLines.last, contains('partial=true'));
        final body = _bodyText(h.repository.requests.single.body);
        expect(
          body,
          contains(
            productionRecordTypes.firstWhere((t) => t.code == _hr).rawFileName,
          ),
        );
        expect(body, isNot(contains('0x13_raw.bin')));
        expect(h.service.lastError.value, isNull);
      },
    );

    test('all types empty is nothing new and uploads nothing', () async {
      final h = await _harness();
      h.session.results = const {};

      final outcome = await h.service.connect();

      expect(outcome, isA<SyncNothingNew>());
      expect(h.repository.requests, isEmpty);
      expect(h.service.lastError.value, isNull);
      expect(await h.auth.readLastFetchAt(), h.now);
    });

    test(
      'all measured types failed is a failed run, not an empty one',
      () async {
        final h = await _harness();
        h.session.results = _everyType(TypeFetchOutcome.refused);

        final outcome = await h.service.connect();

        expect(outcome, isA<SyncFailed>());
        final failed = outcome as SyncFailed;
        expect(failed.canRetryUpload, isFalse);
        expect(failed.hasPendingUpload, isFalse);
        expect(failed.missingTypes, isNotEmpty);
        expect(h.repository.requests, isEmpty);
        expect(h.service.lastError.value, failed.message);
      },
    );

    test('raw-only data beside a measured type is accepted complete', () async {
      final h = await _harness();
      h.session.results = {
        _hr: _result(const [1, 2, 3, 4]),
        _rawOnly: _result(const [9, 8, 7]),
      };

      final outcome = await h.service.connect();

      expect((outcome as SyncAccepted).partial, isFalse);
      final body = _bodyText(h.repository.requests.single.body);
      expect(body, contains('0x26_raw.bin'));
    });

    test('raw-only data alone is accepted, not partial', () async {
      final h = await _harness();
      h.session.results = {
        _rawOnly: _result(const [9, 8, 7]),
      };

      final outcome = await h.service.connect();

      expect((outcome as SyncAccepted).partial, isFalse);
    });

    test(
      'a failed raw-only type does not make a measured sync partial',
      () async {
        final h = await _harness();
        h.session.results = {
          _hr: _result(const [1, 2, 3, 4]),
          _rawOnly: _result(const [], outcome: TypeFetchOutcome.refused),
        };

        final outcome = await h.service.connect();

        expect((outcome as SyncAccepted).partial, isFalse);
        expect(outcome.missingTypes, isEmpty);
      },
    );

    test(
      'a server partial answer is an accepted partial, not success',
      () async {
        final h = await _harness();
        h.repository.respond = (request) => IngestResult(
          sessionId: request.sessionId,
          complete: false,
          types: const {
            '0x01': IngestTypeResult(
              code: '0x01',
              status: IngestStatus.partial,
              dropped: 2,
            ),
          },
        );

        final outcome = await h.service.connect();

        final accepted = outcome as SyncAccepted;
        expect(accepted.partial, isTrue);
        expect(accepted.partialCodes, ['0x01']);
        expect(accepted.message, 'Some data synced');
      },
    );

    test(
      'an unrefreshed cache keeps the accepted result and clears the upload',
      () async {
        final h = await _harness();
        h.afterUploadError = StateError('cache');

        final outcome = await h.service.connect();

        final accepted = outcome as SyncAccepted;
        expect(accepted.partial, isFalse);
        expect(accepted.refreshFailed, isTrue);
        expect(accepted.message, contains('Refresh to see the new data'));
        expect(h.service.hasPendingUpload, isFalse);
        expect(await h.service.retryLastUpload(), isA<SyncFailed>());
        expect(h.repository.requests, hasLength(1));
      },
    );

    test('a fetch that raises an error records that type as failed', () async {
      final h = await _harness();
      h.session.throwOn = {_hr};

      final outcome = await h.service.connect();

      final failed = outcome as SyncFailed;
      expect(failed.missingTypes[_hrKey], TypeFetchOutcome.failed);
      expect(h.repository.requests, isEmpty);
    });
  });

  group('upload retry', () {
    test(
      'a parked POST does not hold the strap lease, stays uploading and blocks a new run',
      () async {
        final h = await _harness();
        h.repository.gate = Completer<void>();
        final run = h.service.connect();
        await h.repository.started.future;

        expect(_op(h), BandSessionOp.none);
        expect(h.service.run.value.phase, SyncPhase.uploading);
        expect(h.service.run.value.isUploading, isTrue);

        final live = await h.band.open(BandSessionOp.liveHr);
        live.release();

        final blocked = await h.service.connect();
        expect(
          (blocked as SyncFailed).message,
          'Wait for the current sync operation to finish',
        );
        expect(h.repository.requests, hasLength(1));

        h.repository.gate!.complete();
        expect(await run, isA<SyncAccepted>());
        expect(h.repository.requests, hasLength(1));
      },
    );

    test('a second Retry during a parked POST sends once', () async {
      final h = await _harness();
      h.repository.error = TimeoutException('no answer');
      await h.service.connect();
      expect(h.service.hasPendingUpload, isTrue);
      h.repository.error = null;
      h.repository.gate = Completer<void>();
      final first = h.service.retryLastUpload();
      await h.repository.started.future;

      final second = await h.service.retryLastUpload();

      expect(
        (second as SyncFailed).message,
        contains('Wait for the current sync'),
      );
      expect(h.repository.requests, hasLength(2));

      h.repository.gate!.complete();
      expect(await first, isA<SyncAccepted>());
      expect(h.repository.requests, hasLength(2));
    });

    test(
      'a timeout retries without the strap with identical bytes and type',
      () async {
        final h = await _harness();
        h.repository.error = TimeoutException('no answer');
        final first = await h.service.connect() as SyncFailed;
        expect(first.canRetryUpload, isTrue);
        expect(first.recovery, SyncRecovery.retryUpload);
        final connects = h.session.connects;
        await h.session.disconnect();

        h.repository.error = null;
        final outcome = await h.service.retryLastUpload();

        expect(outcome, isA<SyncAccepted>());
        expect(h.session.connects, connects);
        expect(h.repository.requests[1].body, h.repository.requests[0].body);
        expect(
          h.repository.requests[1].contentType,
          h.repository.requests[0].contentType,
        );
        expect(
          h.repository.requests[1].sessionId,
          h.repository.requests[0].sessionId,
        );
      },
    );

    test(
      'a 409 is not offered as a retry and a new sync plans a new session',
      () async {
        final h = await _harness();
        h.repository.error = const ApiException(
          type: ApiFailureType.conflict,
          path: '/api/ingest',
          statusCode: 409,
          code: 'session_conflict',
        );

        final outcome = await h.service.connect();

        final failed = outcome as SyncFailed;
        expect(failed.canRetryUpload, isFalse);
        expect(failed.hasPendingUpload, isFalse);
        expect(failed.blockedCode, 'session_conflict');
        expect(failed.failureType, ApiFailureType.conflict);
        expect(failed.recovery, SyncRecovery.syncAgain);
        expect(failed.message, contains('session'));
        expect(h.service.hasPendingUpload, isFalse);
        final firstSession = h.repository.requests.single.sessionId;

        final again = await h.service.retryLastUpload();
        expect((again as SyncFailed).message, contains('No upload'));
        expect(h.repository.requests, hasLength(1));

        h.repository.error = null;
        expect(await h.service.connect(), isA<SyncAccepted>());
        expect(h.repository.requests, hasLength(2));
        expect(h.repository.requests[1].sessionId, isNot(firstSession));
      },
    );

    test('a 503 refusal reads server busy and keeps the retry', () async {
      final h = await _harness();
      h.repository.error = const ApiException(
        type: ApiFailureType.serverBusy,
        path: '/api/ingest',
        statusCode: 503,
      );

      final failed = await h.service.connect() as SyncFailed;

      expect(failed.failureType, ApiFailureType.serverBusy);
      expect(failed.message, contains('server is busy'));
      expect(failed.canRetryUpload, isTrue);
      expect(h.service.hasPendingUpload, isTrue);
    });

    test(
      'a new sync retries the pending upload before fetching again',
      () async {
        final h = await _harness();
        h.repository.error = Exception('offline');

        await h.service.connect();
        expect(h.service.hasPendingUpload, isTrue);
        final connects = h.session.connects;

        await h.service.connect();

        expect(h.session.connects, connects);
        expect(h.repository.requests, hasLength(2));
        expect(h.repository.requests[1].body, h.repository.requests[0].body);
        expect(h.service.hasPendingUpload, isTrue);
        expect(h.service.lastError.value, isNotNull);
      },
    );

    test('a completion for another session is not accepted', () async {
      final h = await _harness();
      h.repository.respond = (_) =>
          const IngestResult(sessionId: 'another-session', complete: true);

      final outcome = await h.service.connect();

      expect(outcome, isA<SyncFailed>());
      expect((outcome as SyncFailed).canRetryUpload, isTrue);
      expect(h.service.hasPendingUpload, isTrue);
      expect(h.afterUploads, 0);
    });

    test(
      'the pending summary follows the held upload and clears on accept',
      () async {
        final h = await _harness();
        expect(h.service.pendingSummary.value, PendingUploadSummary.none);
        h.repository.error = Exception('offline');

        await h.service.connect();

        final held = h.service.pendingSummary.value;
        expect(held.hasPending, isTrue);
        expect(held.parts, 1);
        expect(held.bytes, h.repository.requests[0].body.length);
        expect(held.totalBytes, held.bytes);
        expect(held.sentBytes, 0);
        expect(held.oldestAt, h.now);

        h.repository.error = null;
        await h.service.retryLastUpload();

        expect(h.service.pendingSummary.value, PendingUploadSummary.none);
      },
    );

    test(
      'a retry with no pending upload reports it and keeps the error',
      () async {
        final h = await _harness();

        final outcome = await h.service.retryLastUpload();

        expect((outcome as SyncFailed).message, contains('No upload'));
        expect(h.service.lastError.value, isNull);
        expect(h.repository.requests, isEmpty);
      },
    );
  });

  group('split uploads', () {
    // A budget of 4 KiB keeps two 3000-byte types in separate parts.
    IngestRequestEncoder smallEncoder() =>
        IngestRequestEncoder(maxBytes: 256 * 1024 + 4096);

    Map<int, TypeFetchResult> overBudget() => {
      _hr: _result(List.filled(3000, 1)),
      _stress: _result(List.filled(3000, 2)),
    };

    test('a two-part upload sends both in order and refreshes once', () async {
      final h = await _harness(encoder: smallEncoder());
      h.session.results = overBudget();

      final outcome = await h.service.connect();

      expect(outcome, isA<SyncAccepted>());
      expect((outcome as SyncAccepted).partial, isFalse);
      expect(h.repository.requests, hasLength(2));
      final first = h.repository.requests[0];
      final second = h.repository.requests[1];
      expect(second.sessionId, '${first.sessionId}-p2');
      expect(_bodyText(first.body), contains('name="0x01_raw.bin"'));
      expect(_bodyText(first.body), isNot(contains('name="0x13_raw.bin"')));
      expect(_bodyText(second.body), contains('name="0x13_raw.bin"'));
      expect(_bodyText(second.body), isNot(contains('name="0x01_raw.bin"')));
      expect(_bodyText(first.body), contains('"strapConfig"'));
      expect(_bodyText(second.body), isNot(contains('"strapConfig"')));
      expect(h.afterUploads, 1);
      expect(h.service.hasPendingUpload, isFalse);
      expect(h.service.lastError.value, isNull);
    });

    test(
      'a refused part 2 stays pending and the retry sends only part 2',
      () async {
        final h = await _harness(encoder: smallEncoder());
        h.session.results = overBudget();
        h.repository.respond = (request) {
          if (request.sessionId.endsWith('-p2')) {
            throw TimeoutException('no answer');
          }
          return IngestResult(sessionId: request.sessionId, complete: true);
        };

        final failed = await h.service.connect();

        expect((failed as SyncFailed).canRetryUpload, isTrue);
        expect(failed.hasPendingUpload, isTrue);
        expect(h.repository.requests, hasLength(2));
        expect(h.afterUploads, 0);

        h.repository.respond = (request) =>
            IngestResult(sessionId: request.sessionId, complete: true);
        final retried = await h.service.retryLastUpload();

        expect(retried, isA<SyncAccepted>());
        expect(h.repository.requests, hasLength(3));
        expect(
          h.repository.requests[2].sessionId,
          h.repository.requests[1].sessionId,
        );
        expect(
          h.repository.requests[2].sessionId,
          isNot(h.repository.requests[0].sessionId),
        );
        expect(h.repository.requests[2].body, h.repository.requests[1].body);
        expect(h.afterUploads, 1);
        expect(h.service.hasPendingUpload, isFalse);
        expect(h.service.lastError.value, isNull);
      },
    );

    test(
      'the pending summary counts the confirmed part bytes of a refused part 2',
      () async {
        final h = await _harness(encoder: smallEncoder());
        h.session.results = overBudget();
        h.repository.respond = (request) {
          if (request.sessionId.endsWith('-p2')) {
            throw TimeoutException('no answer');
          }
          return IngestResult(sessionId: request.sessionId, complete: true);
        };

        await h.service.connect();

        final summary = h.service.pendingSummary.value;
        final first = h.repository.requests[0].body.length;
        final second = h.repository.requests[1].body.length;
        expect(summary.parts, 1);
        expect(summary.bytes, second);
        expect(summary.totalBytes, first + second);
        expect(summary.sentBytes, first);
      },
    );
  });

  group('health settings', () {
    test('a reconnect-required error stops the run', () async {
      final h = await _harness();
      h.reconcile = (_) async => throw const HealthConfigError(
        'Malformed HEALTH ACK',
        requiresReconnect: true,
      );

      await h.service.connect();

      expect(h.service.lastError.value, 'Malformed HEALTH ACK');
      expect(h.repository.requests, isEmpty);
    });

    test(
      'a mismatch on a ready link continues with the strap values',
      () async {
        final h = await _harness();
        const actual = HealthConfigSnapshot(
          version: 2,
          spo2AllDay: true,
          sleepBreathing: true,
          spo2LowAlert: 90,
        );
        h.reconcile = (_) async =>
            throw const HealthConfigError('mismatch', actual: actual);

        await h.service.connect();

        expect(h.service.lastError.value, isNull);
        expect(h.repository.requests, hasLength(1));
      },
    );

    test('a mismatch after the link dropped stops the run', () async {
      final h = await _harness();
      h.reconcile = (link) async {
        (link as _FetchLink).ready = false;
        throw const HealthConfigError('link lost', actual: _snapshot);
      };

      await h.service.connect();

      expect(h.service.lastError.value, 'link lost');
      expect(h.repository.requests, isEmpty);
    });
  });

  test('an unexpected failure is reported generically', () async {
    final h = await _harness();
    h.reconcile = (_) async => throw StateError('boom');

    await h.service.connect();

    expect(
      h.service.lastError.value,
      'Sync failed: Something went wrong. Try again.',
    );
  });

  group('setup', () {
    test('a saved first upload ends setup and a retry sends it', () async {
      final h = await _harness();
      h.repository.error = Exception('offline');

      final outcome = await h.service.startSetupSync();

      expect(outcome, isA<SyncFailed>());
      expect((outcome as SyncFailed).hasPendingUpload, isTrue);
      expect(await h.auth.isSetupPending(), isFalse);
      expect(await h.auth.readLastFetchAt(), h.now);

      h.repository.error = null;
      final retried = await h.service.retryLastUpload();

      expect(retried, isA<SyncAccepted>());
      expect(h.repository.requests, hasLength(2));
      expect(h.repository.requests[1].body, h.repository.requests[0].body);
      expect(h.service.lastError.value, isNull);
      expect(await h.auth.isSetupPending(), isFalse);
      expect(h.afterUploads, 1);
    });

    test('a first upload the server needs more time for is sent again by itself '
        'until it is stored', () async {
      final h = await _harness(memoryUploads: true);
      h.repository.error = const ApiException(
        type: ApiFailureType.serverBusy,
        path: '/api/ingest',
        statusCode: 503,
        code: ApiException.requestTimeoutCode,
      );

      final failed = await h.service.startSetupSync() as SyncFailed;

      expect(failed.serverNeedsTime, isTrue);
      expect(failed.message, contains('needs more time'));
      expect(failed.message, isNot(contains('busy')));
      expect(h.repository.requests, hasLength(1));
      await h.service.settled;
      h.service.onDelete();

      fakeAsync((async) {
        void advance(Duration by) {
          h.now = h.now.add(by);
          async.elapse(by);
          async.flushMicrotasks();
        }

        final again = h.restart();
        unawaited(again.scheduleAutoConnect());
        async.flushMicrotasks();
        advance(const Duration(seconds: 29));
        expect(h.repository.requests, hasLength(1));
        advance(const Duration(seconds: 1));
        expect(h.repository.requests, hasLength(2));

        h.repository.error = null;
        advance(const Duration(seconds: 60));

        expect(h.repository.requests, hasLength(3));
        for (final resent in h.repository.requests.skip(1)) {
          expect(resent.sessionId, h.repository.requests.first.sessionId);
          expect(resent.body, h.repository.requests.first.body);
        }
        expect(again.run.value.outcome, isA<SyncAccepted>());
        expect(again.hasPendingUpload, isFalse);
        expect(h.afterUploads, 1);

        advance(const Duration(hours: 1));
        expect(h.repository.requests, hasLength(3));
      });
      expect(h.session.connects, 1);
    });

    test(
      'any accepted upload clears setup pending, even a partial one',
      () async {
        final h = await _harness();
        h.repository.respond = (request) =>
            IngestResult(sessionId: request.sessionId, complete: false);
        await h.auth.markSetupPending();

        await h.service.connect();

        expect(await h.auth.isSetupPending(), isFalse);
        expect(h.service.lastError.value, isNull);
      },
    );

    test('nothing new leaves setup pending and uploads nothing', () async {
      final h = await _harness();
      h.session.results = const {};

      final outcome = await h.service.startSetupSync();

      expect(outcome, isA<SyncNothingNew>());
      expect(h.repository.requests, isEmpty);
      expect(h.afterUploads, 0);
      expect(await h.auth.isSetupPending(), isTrue);
    });

    test('a failed first fetch leaves setup pending', () async {
      final h = await _harness();
      h.session.failure = BandFailure.unreachable;

      await h.service.startSetupSync();

      expect(await h.auth.isSetupPending(), isTrue);
      expect(h.repository.requests, isEmpty);
    });

    test('setup fetches everything when the backend is empty', () async {
      final h = await _harness();
      h.coverage = () async => const SyncCoverage(hasData: false, types: {});

      await h.service.startSetupSync();

      expect(h.link.sinceByCode, isNotEmpty);
      // 0x2C always starts at local midnight.
      for (final e in h.link.sinceByCode.entries.where((e) => e.key != 0x2C)) {
        expect(e.value.isAtSameMomentAs(historyStart), isTrue);
      }
      expect(
        h.link.sinceByCode[0x01]!.isAtSameMomentAs(historyStart),
        isTrue,
        reason: 'The first START asks from 2024-01-01',
      );
      expect(h.link.sinceByCode[0x48]!.isAtSameMomentAs(historyStart), isTrue);
    });

    test(
      'a failed first fetch keeps setup pending and the retry fetches all history',
      () async {
        final auth = AuthKeyStorage(
          store: MemoryStore(),
          settings: testSettings,
        );
        final first = await _harness(auth: auth);
        first.session.failure = BandFailure.unreachable;
        await first.service.startSetupSync();
        expect(await auth.isSetupPending(), isTrue);

        final second = await _harness(auth: auth);
        second.coverage = () async =>
            const SyncCoverage(hasData: false, types: {});

        await second.service.connect();

        expect(second.link.sinceByCode, isNotEmpty);
        for (final e in second.link.sinceByCode.entries.where(
          (e) => e.key != 0x2C,
        )) {
          expect(e.value.isAtSameMomentAs(historyStart), isTrue);
        }
      },
    );

    test('unavailable coverage fails the run without fetching history', () async {
      final h = await _harness();
      h.coverage = () async => throw StateError('coverage unreachable');

      final outcome = await h.service.connect();

      expect(
        (outcome as SyncFailed).message,
        'Sync failed: the server coverage could not be read. Try again.',
      );
      expect(h.session.connects, 0);
      expect(h.repository.requests, isEmpty);
      expect(
        h.traceLines.singleWhere((l) => l.contains('event=run_end')),
        contains('reason=coverage_unavailable'),
      );
    });

    group('connectForSetup', () {
      test(
        'reads health settings under the strapConfig lease and never uploads',
        () async {
          final h = await _harness();
          BandSessionOp? during;
          h.reconcile = (_) async {
            during = _op(h);
            return _snapshot;
          };

          final ok = await h.service.connectForSetup();

          expect(ok, isTrue);
          expect(during, BandSessionOp.strapConfig);
          expect(h.repository.requests, isEmpty);
          expect(await h.auth.readLastFetchAt(), isNull);
          expect(h.service.lastError.value, isNull);
          expect(_op(h), BandSessionOp.none);
        },
      );

      test(
        'a successful run clears the previous error without uploading',
        () async {
          final h = await _harness();
          h.repository.error = Exception('offline');
          await h.service.connect();
          expect(h.service.lastError.value, isNotNull);

          expect(await h.service.connectForSetup(), isTrue);

          expect(h.service.lastError.value, isNull);
        },
      );

      test('a dropped strap fails with the setup message', () async {
        final h = await _harness();
        h.reconcile = (_) async => throw const BandLinkDisconnectedException();

        final ok = await h.service.connectForSetup();

        expect(ok, isFalse);
        expect(h.service.lastError.value, 'Strap disconnected during setup.');
      });
    });
  });

  group('cooldown', () {
    test('the fetch time is saved after the upload, not before it', () async {
      final h = await _harness();
      h.repository.gate = Completer<void>();
      final run = h.service.connect();
      await h.repository.started.future;

      expect(await h.auth.readLastFetchAt(), isNull);

      h.repository.gate!.complete();
      await run;

      expect(await h.auth.readLastFetchAt(), h.now);
    });

    test(
      'a failed upload still records the fetch time after the run',
      () async {
        final h = await _harness();
        h.repository.error = Exception('offline');

        await h.service.connect();

        expect(await h.auth.readLastFetchAt(), h.now);
      },
    );

    test('a failed fetch does not record a fetch time', () async {
      final h = await _harness();
      h.session.failure = BandFailure.unreachable;

      await h.service.connect();

      expect(await h.auth.readLastFetchAt(), isNull);
    });

    test('manual sync ignores the cooldown', () async {
      final h = await _harness();
      await h.auth.saveLastFetchAt(h.now);

      await h.service.connect();

      expect(h.repository.requests, hasLength(1));
    });
  });

  test('auto-sync pauses band alerts instead of skipping', () async {
    final (h, alerts) = await _harnessWithAlerts();

    await h.service.scheduleAutoConnect();

    expect(h.repository.requests, hasLength(1));
    expect(alerts.pauses, 1);
    expect(_op(h), BandSessionOp.bandAlerts);
  });

  group('auto-sync skips silently', () {
    Future<void> expectSkipped(_Harness h, {int connects = 0}) async {
      await h.service.scheduleAutoConnect();
      expect(h.session.connects, connects);
      expect(h.repository.requests, isEmpty);
      expect(h.service.lastError.value, isNull);
    }

    test('after the owner disconnected the strap, until Sync now', () async {
      final h = await _harness();
      await h.band.disconnect();

      await expectSkipped(h);
      await h.service.manualSync();

      expect(h.session.connects, 1);
      expect(h.band.disconnectedByOwner, isFalse);
    });

    test('without a paired strap', () async {

      await expectSkipped(await _harness(paired: false));
    });

    test('while setup is pending', () async {
      final h = await _harness();
      await h.auth.markSetupPending();
      await expectSkipped(h);
    });

    test('while the strap is busy', () async {
      final h = await _harness();
      final live = await h.band.open(BandSessionOp.liveHr);
      await expectSkipped(h, connects: 1);
      live.release();
    });

    test('while a call buzzes through band alerts', () async {
      final (h, alerts) = await _harnessWithAlerts();
      alerts.inCall = true;
      await expectSkipped(h, connects: 1);
      expect(alerts.pauses, 0);
    });

    test('after a rejected auth key', () async {
      final h = await _harness();
      h.session.failure = BandFailure.keyRejected;
      await expectLater(
        h.band.open(BandSessionOp.sync),
        throwsA(isA<BandUnavailable>()),
      );
      expect(h.band.automaticConnectBlocked, isTrue);

      await expectSkipped(h, connects: h.session.connects);
    });

    test('within the cooldown', () async {
      final h = await _harness();
      await h.auth.saveLastFetchAt(h.now.subtract(const Duration(minutes: 14)));
      await expectSkipped(h);
    });

    test('while a waiting upload was tried within the cooldown', () async {
      final h = await _harness();
      h.repository.error = Exception('offline');
      await h.service.connect();
      expect(h.service.hasPendingUpload, isTrue);
      final requests = h.repository.requests.length;

      await h.service.scheduleAutoConnect();

      expect(h.repository.requests, hasLength(requests));
      expect(h.session.connects, 1);
    });
  });

  group('upload choices', () {
    Future<(_Harness, UploadPreferencesStorage, List<ConnectivityResult>)>
    gated({bool wifiOnly = true, bool afterSync = true}) async {
      final h = await _harness();
      final preferences = UploadPreferencesStorage(testSettings);
      preferences.wifiOnly.value = wifiOnly;
      preferences.afterSync.value = afterSync;
      final connection = [ConnectivityResult.mobile];
      h.uploadGate = UploadNetworkGate(
        preferences: preferences,
        check: () async => [...connection],
        changes: const Stream.empty(),
      );
      h.service = h.build();
      await h.auth.saveLastFetchAt(h.now.subtract(const Duration(minutes: 16)));
      return (h, preferences, connection);
    }

    test(
      'Wi-Fi only on mobile data keeps the fetched upload and sends nothing',
      () async {
        final (h, _, _) = await gated();

        await h.service.scheduleAutoConnect();

        expect(h.session.connects, 1);
        expect(h.repository.requests, isEmpty);
        expect(h.service.hasPendingUpload, isTrue);
        final outcome = h.service.run.value.outcome as SyncFailed;
        expect(outcome.hasPendingUpload, isTrue);
        expect(outcome.message, contains('Wi-Fi'));
      },
    );

    test('on Wi-Fi the automatic upload runs', () async {
      final (h, _, connection) = await gated();
      connection
        ..clear()
        ..add(ConnectivityResult.wifi);

      await h.service.scheduleAutoConnect();

      expect(h.repository.requests, hasLength(1));
      expect(h.service.hasPendingUpload, isFalse);
      expect(h.traceLines, contains(contains('trigger=automatic')));
    });

    test('with Wi-Fi only off mobile data uploads', () async {
      final (h, _, _) = await gated(wifiOnly: false);

      await h.service.scheduleAutoConnect();

      expect(h.repository.requests, hasLength(1));
    });

    test(
      'the held upload waits for the next auto-sync on Wi-Fi, with no strap',
      () async {
        final (h, _, connection) = await gated();
        await h.service.scheduleAutoConnect();
        await h.auth.saveLastFetchAt(
          h.now.subtract(const Duration(minutes: 16)),
        );

        await h.service.scheduleAutoConnect();
        expect(h.repository.requests, isEmpty);
        expect(h.session.connects, 1);

        connection
          ..clear()
          ..add(ConnectivityResult.wifi);
        await h.service.scheduleAutoConnect();

        expect(h.repository.requests, hasLength(1));
        expect(h.session.connects, 1);
        expect(h.service.hasPendingUpload, isFalse);
      },
    );

    test(
      'Upload now on mobile data sends nothing until the owner uses mobile data once',
      () async {
        final (h, _, _) = await gated();
        await h.service.scheduleAutoConnect();

        final held = await h.service.retryLastUpload();

        expect((held as SyncFailed).canRetryUpload, isTrue);
        expect(h.repository.requests, isEmpty);

        final sent = await h.service.retryLastUpload(useMobileDataOnce: true);

        expect(sent, isA<SyncAccepted>());
        expect(h.repository.requests, hasLength(1));
        expect(h.service.hasPendingUpload, isFalse);
      },
    );

    test('mobile data once does not turn Wi-Fi only off', () async {
      final (h, preferences, _) = await gated();
      await h.service.scheduleAutoConnect();

      await h.service.retryLastUpload(useMobileDataOnce: true);

      expect(preferences.wifiOnly.value, isTrue);
    });

    test(
      'upload after sync off keeps the fetched upload even on Wi-Fi',
      () async {
        final (h, _, connection) = await gated(afterSync: false);
        connection
          ..clear()
          ..add(ConnectivityResult.wifi);

        await h.service.scheduleAutoConnect();

        expect(h.repository.requests, isEmpty);
        expect(h.service.hasPendingUpload, isTrue);

        final sent = await h.service.retryLastUpload();

        expect(sent, isA<SyncAccepted>());
        expect(h.repository.requests, hasLength(1));
      },
    );

    test('Sync now is the owner asking and is not held', () async {
      final (h, _, _) = await gated();

      final outcome = await h.service.connect();

      expect(outcome, isA<SyncAccepted>());
      expect(h.repository.requests, hasLength(1));
    });

    test('an upload held for Wi-Fi goes once when Wi-Fi returns, never on '
        'mobile data, with no strap', () async {
      final (h, _, connection) = await gated();
      await h.service.scheduleAutoConnect();
      expect(h.service.uploadHeld, isTrue);

      Future<void> becomes(ConnectivityResult result) async {
        connection
          ..clear()
          ..add(result);
        await h.uploadGate!.refresh();
        await pumpEventQueue();
      }

      await becomes(ConnectivityResult.none);
      await becomes(ConnectivityResult.mobile);
      expect(h.repository.requests, isEmpty);

      await becomes(ConnectivityResult.wifi);
      await h.service.settled;
      await becomes(ConnectivityResult.none);
      await becomes(ConnectivityResult.wifi);

      expect(h.repository.requests, hasLength(1));
      expect(h.session.connects, 1);
      expect(h.service.hasPendingUpload, isFalse);
      expect(h.service.uploadHeld, isFalse);
    });

    test('a connection change does not send an upload held because upload '
        'after sync is off', () async {
      final (h, _, connection) = await gated(afterSync: false);
      await h.service.scheduleAutoConnect();

      connection
        ..clear()
        ..add(ConnectivityResult.wifi);
      await h.uploadGate!.refresh();
      await pumpEventQueue();

      expect(h.repository.requests, isEmpty);
      expect(h.service.hasPendingUpload, isTrue);
    });
  });

  group('automatic requests', () {
    test('two in a row share one sync, neither ends before it, and the next '
        'one inside the cooldown does nothing', () async {
      final h = await _harness();
      await h.auth.saveLastFetchAt(h.now.subtract(const Duration(minutes: 16)));
      h.repository.gate = Completer<void>();
      var secondEnded = false;

      final first = h.service.scheduleAutoConnect();
      final second = h.service.scheduleAutoConnect().then(
        (_) => secondEnded = true,
      );
      await h.repository.started.future;
      await pumpEventQueue();
      expect(secondEnded, isFalse);

      h.repository.gate!.complete();
      await Future.wait([first, second]);
      await h.service.scheduleAutoConnect();

      expect(h.session.connects, 1);
      expect(h.repository.requests, hasLength(1));
    });
  });

  group('auto-sync after the cooldown', () {
    test('runs once the last fetch is older than the cooldown', () async {
      final h = await _harness();
      await h.auth.saveLastFetchAt(h.now.subtract(const Duration(minutes: 16)));

      await h.service.scheduleAutoConnect();

      expect(h.repository.requests, hasLength(1));
    });

    test(
      'after a restart it resends the saved upload exactly and does not touch the strap',
      () async {
        final h = await _harness();
        h.repository.gate = Completer<void>();
        // The app is killed while the first send waits for its reply.
        unawaited(h.service.connect());
        await h.repository.started.future;
        h.repository.gate = null;
        await h.session.disconnect();
        final coverageReads = h.coverageFetches;
        h.restart();

        await h.service.scheduleAutoConnect();

        expect(h.repository.requests, hasLength(2));
        expect(h.repository.requests[1].body, h.repository.requests[0].body);
        expect(
          h.repository.requests[1].sessionId,
          h.repository.requests[0].sessionId,
        );
        expect(h.session.connects, 1);
        expect(h.session.current, isNull);
        expect(h.coverageFetches, coverageReads);
        expect(h.service.hasPendingUpload, isFalse);
        expect(h.service.run.value.outcome, isA<SyncAccepted>());
        await h.service.settled;
        expect(h.metadata.data, isEmpty);
      },
    );

    test(
      'a restored upload is resent even though the last fetch is recent',
      () async {
        final h = await _harness();
        h.repository.gate = Completer<void>();
        // The app is killed after the fetch, while the first send waits.
        unawaited(h.service.connect());
        await h.repository.started.future;
        h.repository.gate = null;
        await h.session.disconnect();
        await h.auth.saveLastFetchAt(h.now);
        final coverageReads = h.coverageFetches;
        h.restart();

        await h.service.scheduleAutoConnect();

        expect(h.repository.requests, hasLength(2));
        expect(
          h.repository.requests[1].sessionId,
          h.repository.requests[0].sessionId,
        );
        expect(h.repository.requests[1].body, h.repository.requests[0].body);
        expect(h.session.connects, 1);
        expect(h.coverageFetches, coverageReads);
        expect(h.service.hasPendingUpload, isFalse);
      },
    );

    test(
      'a saved retry time still holds the resend while the last fetch is recent',
      () async {
        final h = await _harness();
        h.repository.error = const ApiException(
          type: ApiFailureType.rateLimited,
          path: '/api/ingest',
          statusCode: 429,
          code: 'rate_limited',
          retryAfter: '600',
        );
        await h.service.connect();
        await h.service.settled;
        final again = h.restart();
        h.repository.error = null;

        h.now = h.now.add(const Duration(minutes: 5));
        await again.scheduleAutoConnect();
        expect(h.repository.requests, hasLength(1));
        expect(again.hasPendingUpload, isTrue);

        // The retry time has passed; the 15-minute fetch cooldown has not.
        h.now = h.now.add(const Duration(minutes: 7));
        await again.scheduleAutoConnect();

        expect(h.repository.requests, hasLength(2));
        expect(h.session.connects, 1);
        expect(again.hasPendingUpload, isFalse);
      },
    );

    test('a confirmed resend lets the next auto-sync fetch normally', () async {
      final h = await _harness();
      h.repository.gate = Completer<void>();
      unawaited(h.service.connect());
      await h.repository.started.future;
      h.repository.gate = null;
      await h.session.disconnect();
      h.restart();
      await h.service.scheduleAutoConnect();
      final resentSession = h.repository.requests[1].sessionId;

      // The gap applies after the resend: no fetch yet.
      await h.service.scheduleAutoConnect();
      expect(h.repository.requests, hasLength(2));
      expect(h.session.connects, 1);

      h.now = h.now.add(const Duration(minutes: 16));
      await h.service.scheduleAutoConnect();

      expect(h.session.connects, 2);
      expect(h.repository.requests, hasLength(3));
      expect(h.repository.requests[2].sessionId, isNot(resentSession));
      expect(
        _bodyText(h.repository.requests[2].body),
        contains('0x01_raw.bin'),
      );
    });

    test(
      'a failed auto resend keeps the upload and waits out the gap',
      () async {
        final h = await _harness();
        h.repository.gate = Completer<void>();
        unawaited(h.service.connect());
        await h.repository.started.future;
        h.repository.gate = null;
        h.repository.error = TimeoutException('no answer');
        h.restart();

        await h.service.scheduleAutoConnect();

        expect(h.service.hasPendingUpload, isTrue);
        expect(h.repository.requests, hasLength(2));
        await h.service.scheduleAutoConnect();
        expect(h.repository.requests, hasLength(2));
        expect(h.session.connects, 1);

        // After the gap the same saved bytes go again, still without the strap.
        h.repository.error = null;
        h.now = h.now.add(const Duration(minutes: 16));
        await h.session.disconnect();
        await h.service.scheduleAutoConnect();

        expect(h.repository.requests, hasLength(3));
        expect(h.repository.requests[2].body, h.repository.requests[0].body);
        expect(h.session.connects, 1);
        expect(h.service.hasPendingUpload, isFalse);
      },
    );

    test('re-checks setup pending after the delay', () async {
      final h = await _harness();
      final gate = Completer<void>();
      h.service = SyncOrchestratorService(
        band: h.band,
        auth: h.auth,
        reconcileWithinSession: (link) => h.reconcile(link),
        fetchCoverage: () {
          h.coverageFetches++;
          return h.coverage();
        },
        repository: () => h.repository,
        afterUpload: () async => h.afterUploads++,
        pendingStore: h.store,
        now: () => h.now,
        delay: (_) => gate.future,
      );
      await h.auth.saveLastFetchAt(h.now.subtract(const Duration(minutes: 16)));

      final run = h.service.scheduleAutoConnect();
      await Future<void>.delayed(Duration.zero);
      await h.auth.markSetupPending();
      gate.complete();
      await run;

      expect(h.session.connects, 0);
      expect(h.repository.requests, isEmpty);
    });
  });

  group('ingest results and restart-safe retry', () {
    const origin = 'https://example.test';

    IngestRequestEncoder smallEncoder() =>
        IngestRequestEncoder(maxBytes: 256 * 1024 + 4096);

    Map<int, TypeFetchResult> twoTypes() => {
      _hr: _result(List.filled(3000, 1)),
      _stress: _result(List.filled(3000, 2)),
    };

    IngestResult answer(
      SyncUploadRequest request,
      Map<String, IngestTypeResult> types, {
      bool complete = true,
    }) => IngestResult(
      sessionId: request.sessionId,
      complete: complete,
      types: types,
    );

    IngestTypeResult accepted(String code, {int rows = 5}) => IngestTypeResult(
      code: code,
      status: IngestStatus.accepted,
      dropped: 0,
      rows: rows,
    );

    IngestTypeResult rejected(String code) => IngestTypeResult(
      code: code,
      status: IngestStatus.partial,
      dropped: 0,
      warnings: const ['type_rejected reason=bad_record_size'],
    );

    String sessionIdOf(Uint8List body) =>
        RegExp(r'"sessionId":"([^"]+)"').firstMatch(_bodyText(body))!.group(1)!;

    /// A real [SyncService] over a mocked Dio. Every request is recorded
    /// with its exact bytes and headers before the adapter answers.
    ({
      DioAdapter adapter,
      List<({Uint8List body, Map<String, dynamic> headers})> sent,
    })
    wireSyncService(_Harness h) {
      final dio = Dio(BaseOptions(validateStatus: (_) => true));
      final sent = <({Uint8List body, Map<String, dynamic> headers})>[];
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            sent.add((
              body: Uint8List.fromList(options.data as List<int>),
              headers: Map<String, dynamic>.of(options.headers),
            ));
            handler.next(options);
          },
        ),
      );
      final adapter = DioAdapter(dio: dio);
      h.repositoryOverride = SyncService(
        testServer(url: origin),
        dio: dio,
      );
      return (adapter: adapter, sent: sent);
    }

    void replyWith(DioAdapter adapter, int status, Object? body) {
      adapter.reset();
      adapter.onPost(
        '$origin/api/ingest',
        (server) => server.reply(status, body),
        data: Matchers.any,
      );
    }

    void replyLost(DioAdapter adapter) {
      adapter.reset();
      adapter.onPost(
        '$origin/api/ingest',
        (server) => server.throws(
          500,
          DioException.receiveTimeout(
            timeout: const Duration(minutes: 2),
            requestOptions: RequestOptions(path: '/api/ingest'),
          ),
        ),
        data: Matchers.any,
      );
    }

    test(
      'a lost reply is resent as the exact frozen body and returns the recorded result',
      () async {
        final h = await _harness();
        final wire = wireSyncService(h);
        replyLost(wire.adapter);

        final first = await h.service.connect() as SyncFailed;

        expect(first.canRetryUpload, isTrue);
        expect(first.hasPendingUpload, isTrue);
        final sessionId = sessionIdOf(wire.sent.single.body);
        replyWith(wire.adapter, 200, {
          'sessionId': sessionId,
          'complete': true,
          'types': {
            '0x01': {
              'status': 'accepted',
              'rows': 1,
              'dropped': 0,
              'flagged': 0,
              'trailingBytes': 0,
              'warnings': <String>[],
              'dataThrough': '2026-12-10T08:00:00Z',
            },
          },
          'warnings': <String>[],
        });

        final retried = await h.service.retryLastUpload() as SyncAccepted;

        expect(retried.partial, isFalse);
        expect(retried.storedRows, 1);
        expect(wire.sent, hasLength(2));
        expect(wire.sent[1].body, wire.sent[0].body);
        expect(sessionIdOf(wire.sent[1].body), sessionId);
        expect(
          wire.sent[1].headers[Headers.contentTypeHeader],
          wire.sent[0].headers[Headers.contentTypeHeader],
        );
        expect(h.service.hasPendingUpload, isFalse);
      },
    );

    test('an unreadable reply is resent the same way', () async {
      final h = await _harness();
      final wire = wireSyncService(h);
      replyWith(wire.adapter, 200, '<html>proxy error</html>');

      final first = await h.service.connect() as SyncFailed;

      expect(first.canRetryUpload, isTrue);
      expect(h.service.hasPendingUpload, isTrue);
      final sessionId = sessionIdOf(wire.sent.single.body);
      replyWith(wire.adapter, 200, {
        'sessionId': sessionId,
        'complete': true,
        'types': <String, dynamic>{},
        'warnings': <String>[],
      });

      expect(await h.service.retryLastUpload(), isA<SyncAccepted>());
      expect(wire.sent[1].body, wire.sent[0].body);
    });

    test(
      'a restart between send and reply resends the same body and session id',
      () async {
        final h = await _harness();
        h.repository.gate = Completer<void>();
        // The app is killed while this send waits for its reply.
        unawaited(h.service.connect());
        await h.repository.started.future;
        expect(h.metadata.data, isNotEmpty);
        h.repository.gate = null;

        final restarted = h.restart();
        expect(restarted.hasPendingUpload, isFalse);
        await restarted.restorePending();
        expect(restarted.hasPendingUpload, isTrue);
        final outcome = await restarted.retryLastUpload();

        expect(outcome, isA<SyncAccepted>());
        expect(h.repository.requests, hasLength(2));
        expect(h.repository.requests[1].body, h.repository.requests[0].body);
        expect(
          h.repository.requests[1].sessionId,
          h.repository.requests[0].sessionId,
        );
        expect(
          h.repository.requests[1].contentType,
          h.repository.requests[0].contentType,
        );
        expect(h.session.connects, 1);
        await restarted.settled;
        expect(h.metadata.data, isEmpty);
        expect(
          h.folder.existsSync() && h.folder.listSync().isNotEmpty,
          isFalse,
        );
      },
    );

    test(
      'a restart then a new sync resends the saved upload before fetching',
      () async {
        final h = await _harness();
        h.repository.error = TimeoutException('no answer');
        await h.service.connect();
        h.repository.error = null;
        h.restart();

        final outcome = await h.service.connect();

        expect(outcome, isA<SyncAccepted>());
        expect(h.repository.requests[1].body, h.repository.requests[0].body);
        expect(
          h.repository.requests[1].sessionId,
          h.repository.requests[0].sessionId,
        );
        // Resent first; the run then fetches what the strap holds now.
        expect(h.repository.requests, hasLength(3));
        expect(
          h.repository.requests[2].sessionId,
          isNot(h.repository.requests[0].sessionId),
        );
      },
    );

    test(
      'a restart after part 1 was confirmed resends only the unconfirmed part',
      () async {
        final h = await _harness(encoder: smallEncoder());
        h.session.results = twoTypes();
        h.repository.respond = (request) {
          if (request.sessionId.endsWith('-p2')) {
            throw TimeoutException('no answer');
          }
          return IngestResult(sessionId: request.sessionId, complete: true);
        };
        await h.service.connect();
        h.repository.respond = (request) =>
            IngestResult(sessionId: request.sessionId, complete: true);

        final restarted = h.restart();
        final outcome = await restarted.retryLastUpload();

        expect(outcome, isA<SyncAccepted>());
        expect(h.repository.requests, hasLength(3));
        expect(
          h.repository.requests[2].sessionId,
          h.repository.requests[1].sessionId,
        );
        expect(h.repository.requests[2].body, h.repository.requests[1].body);
        expect(h.afterUploads, 1);
      },
    );

    test('a confirmed result removes the saved upload', () async {
      final h = await _harness();

      await h.service.connect();
      await h.service.settled;

      expect(h.metadata.data, isEmpty);
      final restarted = h.restart();
      await restarted.restorePending();
      expect(restarted.hasPendingUpload, isFalse);
    });

    test(
      'a saved upload is dropped when the origin or key changed before the restart',
      () async {
        final h = await _harness();
        h.repository.error = TimeoutException('no answer');
        await h.service.connect();
        h.repository.destinationId = 'dest-b';

        final restarted = h.restart();
        await restarted.restorePending();
        await restarted.settled;

        expect(restarted.hasPendingUpload, isFalse);
        expect(h.metadata.data, isEmpty);
        expect(h.repository.requests, hasLength(1));
      },
    );

    test(
      'a saved body that no longer matches is dropped, never resent',
      () async {
        final h = await _harness();
        h.repository.error = TimeoutException('no answer');
        await h.service.connect();
        (h.folder.listSync(recursive: true).whereType<File>().single)
            .writeAsBytesSync([0, 0, 0]);

        final restarted = h.restart();
        final outcome = await restarted.retryLastUpload();

        expect((outcome as SyncFailed).message, contains('No upload'));
        expect(h.repository.requests, hasLength(1));
      },
    );

    test('an upload that cannot be saved is not sent', () async {
      final h = await _harness();
      h.store = _SaveFails();
      h.service = h.build();

      final outcome = await h.service.connect();

      final failed = outcome as SyncFailed;
      expect(failed.message, contains('nothing was sent'));
      expect(failed.hasPendingUpload, isFalse);
      expect(failed.canRetryUpload, isFalse);
      expect(h.repository.requests, isEmpty);
      expect(h.service.hasPendingUpload, isFalse);
    });

    test(
      'a saved upload that cannot be read leaves no pending upload',
      () async {
        final h = await _harness();
        h.store = _LoadFails();
        h.service = h.build();

        final outcome = await h.service.retryLastUpload();

        expect((outcome as SyncFailed).message, contains('No upload'));
        expect(h.service.hasPendingUpload, isFalse);
      },
    );

    test(
      'type_rejected is not resent; the type is fetched again under a new session and its sibling stays stored',
      () async {
        final h = await _harness();
        h.session.results = {
          _hr: _result(const [1, 2, 3, 4]),
          _stress: _result(const [5, 6, 7, 8]),
        };
        h.repository.respond = (request) => answer(request, {
          '0x01': rejected('0x01'),
          '0x13': accepted('0x13', rows: 5),
        }, complete: false);

        final outcome = await h.service.connect() as SyncAccepted;

        expect(outcome.partial, isTrue);
        expect(outcome.rejectedCodes, ['0x01']);
        expect(outcome.partialCodes, isEmpty);
        expect(outcome.storedRows, 5);
        expect(outcome.canRetryUpload, isFalse);
        expect(h.service.hasPendingUpload, isFalse);
        expect(h.repository.requests, hasLength(1));
        await h.service.settled;
        expect(h.metadata.data, isEmpty);
        expect(await h.service.retryLastUpload(), isA<SyncFailed>());
        expect(await h.restart().retryLastUpload(), isA<SyncFailed>());
        expect(h.repository.requests, hasLength(1));

        h.repository.respond = (request) => answer(request, {
          '0x01': accepted('0x01'),
          '0x13': accepted('0x13'),
        });
        final next = await h.service.connect();

        expect(next, isA<SyncAccepted>());
        expect(h.repository.requests, hasLength(2));
        expect(
          h.repository.requests[1].sessionId,
          isNot(h.repository.requests[0].sessionId),
        );
        expect(
          _bodyText(h.repository.requests[1].body),
          contains('0x01_raw.bin'),
        );
      },
    );

    test(
      'a rejected 0x05 or 0x06 withholds both marks and both are fetched again',
      () async {
        for (final failing in ['0x05', '0x06']) {
          final h = await _harness();
          final other = failing == '0x05' ? '0x06' : '0x05';
          h.repository.respond = (request) => answer(request, {
            failing: rejected(failing),
            other: accepted(other, rows: 3),
            '0x01': accepted('0x01', rows: 4),
          }, complete: false);

          final outcome = await h.service.connect() as SyncAccepted;

          expect(outcome.rejectedCodes, ['0x05', '0x06'], reason: failing);
          expect(outcome.storedRows, 4, reason: failing);
          expect(outcome.partial, isTrue, reason: failing);
          expect(h.service.hasPendingUpload, isFalse, reason: failing);
          expect(h.repository.requests, hasLength(1), reason: failing);
        }
      },
    );

    test(
      'a readable partial is committed and never resent to repair it',
      () async {
        final h = await _harness();
        h.repository.respond = (request) => answer(request, {
          '0x01': const IngestTypeResult(
            code: '0x01',
            status: IngestStatus.partial,
            dropped: 0,
            rows: 9,
            trailingBytes: 4,
            warnings: ['trailing_fragment offset=16892 count=4'],
          ),
        }, complete: false);

        final outcome = await h.service.connect() as SyncAccepted;

        expect(outcome.partial, isTrue);
        expect(outcome.partialCodes, ['0x01']);
        expect(outcome.rejectedCodes, isEmpty);
        expect(outcome.storedRows, 9);
        expect(outcome.canRetryUpload, isFalse);
        expect(h.service.hasPendingUpload, isFalse);
        expect(h.afterUploads, 1);
        expect(
          (await h.service.retryLastUpload() as SyncFailed).message,
          contains('No upload'),
        );
        expect(await h.restart().retryLastUpload(), isA<SyncFailed>());
        expect(h.repository.requests, hasLength(1));
      },
    );

    test(
      '422 invalid_catalog stores nothing and the same body is not sent again',
      () async {
        final h = await _harness();
        final wire = wireSyncService(h);
        replyWith(wire.adapter, 422, {
          'error': {'code': 'invalid_catalog', 'message': 'catalog rejected'},
        });

        final outcome = await h.service.startSetupSync() as SyncFailed;

        expect(outcome.requestRejected, isTrue);
        expect(outcome.failureType, ApiFailureType.clientError);
        expect(outcome.canRetryUpload, isFalse);
        expect(outcome.hasPendingUpload, isFalse);
        expect(outcome.recovery, SyncRecovery.syncAgain);
        expect(outcome.message, contains('none of it'));
        expect(h.afterUploads, 0);
        expect(await h.auth.isSetupPending(), isTrue);
        expect(h.service.hasPendingUpload, isFalse);
        await h.service.settled;
        expect(h.metadata.data, isEmpty);
        expect(await h.restart().retryLastUpload(), isA<SyncFailed>());
        expect(wire.sent, hasLength(1));
      },
    );

    test(
      '400 malformed multipart stores nothing and a new sync uses a new session',
      () async {
        final h = await _harness();
        final wire = wireSyncService(h);
        replyWith(wire.adapter, 400, {
          'error': {'code': 'malformed_multipart', 'message': 'bad form'},
        });

        final outcome = await h.service.connect() as SyncFailed;

        expect(outcome.requestRejected, isTrue);
        expect(outcome.hasPendingUpload, isFalse);
        expect(h.afterUploads, 0);
        expect(wire.sent, hasLength(1));
        final firstSession = sessionIdOf(wire.sent.single.body);

        replyWith(wire.adapter, 200, {
          'sessionId': 'x',
          'complete': true,
          'types': <String, dynamic>{},
          'warnings': <String>[],
        });
        // The next session id differs, so the server's answer names it.
        final again = await h.service.connect();

        expect(again, isA<SyncFailed>());
        expect(wire.sent, hasLength(2));
        expect(sessionIdOf(wire.sent[1].body), isNot(firstSession));
      },
    );

    test('a 422 on part 2 keeps part 1 as stored and drops the rest', () async {
      final h = await _harness(encoder: smallEncoder());
      h.session.results = twoTypes();
      h.repository.respond = (request) {
        if (request.sessionId.endsWith('-p2')) {
          throw const ApiException(
            type: ApiFailureType.clientError,
            path: '/api/ingest',
            statusCode: 422,
            code: 'invalid_catalog',
          );
        }
        return IngestResult(sessionId: request.sessionId, complete: true);
      };

      final outcome = await h.service.connect() as SyncFailed;

      expect(outcome.requestRejected, isTrue);
      expect(h.repository.requests, hasLength(2));
      expect(h.service.hasPendingUpload, isFalse);
      expect(h.afterUploads, 0);
      await h.service.settled;
      expect(h.metadata.data, isEmpty);
    });

    test(
      'a 409 session conflict is not resent after a restart either',
      () async {
        final h = await _harness();
        h.repository.error = const ApiException(
          type: ApiFailureType.conflict,
          path: '/api/ingest',
          statusCode: 409,
          code: 'session_conflict',
        );

        final outcome = await h.service.connect() as SyncFailed;

        expect(outcome.requestRejected, isFalse);
        expect(outcome.canRetryUpload, isFalse);
        await h.service.settled;
        // The blocked bytes stay saved, but are never sent again.
        expect(h.metadata.data, isNotEmpty);
        final again = h.restart();
        expect(await again.retryLastUpload(), isA<SyncFailed>());
        expect(again.hasPendingUpload, isFalse);
        expect(again.hasBlockedUpload, isTrue);
        expect(h.repository.requests, hasLength(1));
      },
    );

    test('progress moves only on confirmed server results', () async {
      final h = await _harness(encoder: smallEncoder());
      h.session.results = twoTypes();
      h.service.run.listen(h.snapshots.add);
      h.repository.respond = (request) {
        if (request.sessionId.endsWith('-p2')) {
          throw TimeoutException('no answer');
        }
        return IngestResult(sessionId: request.sessionId, complete: true);
      };

      await h.service.connect();

      int highest() =>
          h.snapshots.map((s) => s.progressPct).reduce((a, b) => a > b ? a : b);
      // 80 is the finished fetch; 90 is part 1 of 2 confirmed.
      expect(highest(), 90);
      expect(h.snapshots.any((s) => s.progressPct == 100), isFalse);

      h.repository.respond = (request) =>
          IngestResult(sessionId: request.sessionId, complete: true);
      h.snapshots.clear();
      await h.service.retryLastUpload();

      expect(h.snapshots.any((s) => s.progressPct == 100), isTrue);
      expect(
        h.snapshots
            .takeWhile((s) => s.progressPct != 100)
            .every((s) => s.progressPct <= 80),
        isTrue,
      );
    });
  });

  group('last sync per kind', () {
    SyncKindEntry entryOf(_Harness h, SyncKind kind) =>
        h.service.kinds.value.entryOf(kind);

    test(
      'an accepted upload marks the kinds done with the server rows',
      () async {
        final h = await _harness();
        h.session.results = {_stress: _result(List.filled(8, 2))};
        h.repository.respond = (request) => IngestResult(
          sessionId: request.sessionId,
          complete: true,
          types: const {
            _stressKey: IngestTypeResult(
              code: _stressKey,
              status: IngestStatus.accepted,
              dropped: 0,
              rows: 1440,
            ),
          },
        );

        await h.service.connect();

        final stress = entryOf(h, SyncKind.stress);
        expect(stress.status, SyncKindStatus.done);
        expect(stress.rows, 1440);
        expect(stress.lastGoodAt, h.now);
        expect(entryOf(h, SyncKind.sleep).status, SyncKindStatus.done);
        expect(h.service.kinds.value.doneCount, SyncKind.values.length);
      },
    );

    test(
      'a type the strap did not finish fails its kind and no other',
      () async {
        final h = await _harness();
        h.session.results = {
          _stress: _result(const [], outcome: TypeFetchOutcome.refused),
        };

        await h.service.connect();

        final stress = entryOf(h, SyncKind.stress);
        expect(stress.status, SyncKindStatus.failed);
        expect(stress.fetchOutcome, TypeFetchOutcome.refused);
        expect(h.service.kinds.value.failedCount, 1);
      },
    );

    test('a structural rejection fails the kind after the upload', () async {
      final h = await _harness();
      h.session.results = {
        _hr: _result(List.filled(8, 1)),
        _stress: _result(List.filled(8, 2)),
      };
      h.repository.respond = (request) => IngestResult(
        sessionId: request.sessionId,
        complete: false,
        types: const {
          _hrKey: IngestTypeResult(
            code: _hrKey,
            status: IngestStatus.accepted,
            dropped: 0,
            rows: 7,
          ),
          _stressKey: IngestTypeResult(
            code: _stressKey,
            status: IngestStatus.partial,
            dropped: 0,
            warnings: ['type_rejected reason=bad_record_size'],
          ),
        },
      );

      await h.service.connect();

      final stress = entryOf(h, SyncKind.stress);
      expect(stress.status, SyncKindStatus.failed);
      expect(stress.rejected, isTrue);
      expect(entryOf(h, SyncKind.heartRate).rows, 7);
      expect(entryOf(h, SyncKind.heartRate).status, SyncKindStatus.done);
    });

    test('a refused upload leaves the kinds fetched with no rows', () async {
      final h = await _harness();
      h.repository.error = TimeoutException('no answer');

      final outcome = await h.service.connect() as SyncFailed;

      expect(outcome.hasPendingUpload, isTrue);
      expect(entryOf(h, SyncKind.heartRate).status, SyncKindStatus.done);
      expect(entryOf(h, SyncKind.heartRate).rows, isNull);
      expect(entryOf(h, SyncKind.heartRate).lastGoodAt, isNull);
    });

    test('a new run keeps the last good time and clears the rest', () async {
      final h = await _harness();
      h.repository.respond = (request) => IngestResult(
        sessionId: request.sessionId,
        complete: true,
        types: const {
          _hrKey: IngestTypeResult(
            code: _hrKey,
            status: IngestStatus.accepted,
            dropped: 0,
            rows: 3,
          ),
        },
      );
      await h.service.connect();
      final first = h.now;
      h.now = h.now.add(const Duration(hours: 1));
      h.link.results[_hr] = _result(
        const [],
        outcome: TypeFetchOutcome.timedOut,
      );

      await h.service.connect();

      final heart = entryOf(h, SyncKind.heartRate);
      expect(heart.status, SyncKindStatus.failed);
      expect(heart.lastGoodAt, first);
    });

    test(
      'the kinds pass from waiting to pulling to done during the fetch',
      () async {
        final h = await _harness();
        final seen = <String>[];
        h.service.kinds.listen((kinds) {
          final current = kinds.current;
          if (current != null && (seen.isEmpty || seen.last != current.name)) {
            seen.add(current.name);
          }
        });

        await h.service.connect();

        // The strap is read in fetch order: daily resting HR first, then sleep,
        // then the per-minute heart rate.
        expect(seen.first, SyncKind.restingHr.name);
        expect(
          seen.indexOf(SyncKind.sleep.name),
          lessThan(seen.indexOf(SyncKind.heartRate.name)),
        );
      },
    );

    test('the last sync per kind is the same after a restart', () async {
      final h = await _harness();
      h.session.results = {
        _hr: _result(List.filled(8, 1)),
        _stress: _result(List.filled(8, 2)),
      };
      h.repository.respond = (request) => IngestResult(
        sessionId: request.sessionId,
        complete: false,
        types: const {
          _hrKey: IngestTypeResult(
            code: _hrKey,
            status: IngestStatus.accepted,
            dropped: 0,
            rows: 7,
          ),
          _stressKey: IngestTypeResult(
            code: _stressKey,
            status: IngestStatus.partial,
            dropped: 0,
            warnings: ['type_rejected reason=bad_record_size'],
          ),
        },
      );
      await h.service.connect();
      await h.service.settled;
      final before = h.service.kinds.value;

      final again = h.restart();
      await again.restorePending();

      final after = again.kinds.value;
      expect(after.hasRun, isTrue);
      for (final kind in SyncKind.values) {
        final was = before.entryOf(kind);
        final now = after.entryOf(kind);
        expect(now.status, was.status, reason: kind.name);
        expect(now.rows, was.rows, reason: kind.name);
        expect(now.rejected, was.rejected, reason: kind.name);
        expect(now.lastGoodAt, was.lastGoodAt, reason: kind.name);
      }
      expect(
        SyncKindsController(sync: again).state,
        SyncKindsController(sync: h.service).state,
      );
      expect(SyncKindsController(sync: again).state, SyncKindsPageState.failed);
      expect(after.entryOf(SyncKind.heartRate).rows, 7);
      expect(after.entryOf(SyncKind.stress).status, SyncKindStatus.failed);
      expect(after.entryOf(SyncKind.stress).rejected, isTrue);
      expect(after.entryOf(SyncKind.stress).lastGoodAt, isNull);
    });

    test(
      'last checked, newest sample and last error are the same after a restart',
      () async {
        final h = await _harness();
        final through = DateTime.utc(2026, 12, 10, 8, 30);
        h.session.results = {
          _hr: _result(List.filled(8, 1)),
          _stress: _result(const [], outcome: TypeFetchOutcome.badPage),
        };
        h.repository.respond = (request) => IngestResult(
          sessionId: request.sessionId,
          complete: true,
          types: {
            _hrKey: IngestTypeResult(
              code: _hrKey,
              status: IngestStatus.accepted,
              dropped: 0,
              rows: 7,
              dataThrough: through,
            ),
          },
        );
        await h.service.connect();
        await h.service.settled;

        final again = h.restart();
        await again.restorePending();

        final heart = again.kinds.value.entryOf(SyncKind.heartRate);
        expect(heart.lastCheckedAt, h.now);
        expect(heart.newestSampleAt, through);
        expect(heart.lastGoodAt, h.now);
        expect(heart.lastError, isNull);
        final stress = again.kinds.value.entryOf(SyncKind.stress);
        expect(stress.lastCheckedAt, h.now);
        expect(stress.lastError, 'badPage');
        expect(stress.lastErrorAt, h.now);
        expect(stress.lastGoodAt, isNull);
        expect(stress.newestSampleAt, isNull);
      },
    );

    test('a kind that was never synced stays empty after a restart', () async {
      final h = await _harness();
      final again = h.restart();
      await again.restorePending();

      expect(again.kinds.value.hasRun, isFalse);
      expect(again.kinds.value.started, isFalse);
      expect(
        again.kinds.value.entries.every((e) => e.lastGoodAt == null),
        isTrue,
      );
    });

    test('bytes the server has not answered for are not complete after a '
        'restart', () async {
      final h = await _harness();
      h.repository.error = TimeoutException('no answer');
      await h.service.connect();
      await h.service.settled;
      expect(entryOf(h, SyncKind.heartRate).status, SyncKindStatus.done);

      final again = h.restart();
      await again.restorePending();

      final heart = again.kinds.value.entryOf(SyncKind.heartRate);
      expect(heart.status, SyncKindStatus.waiting);
      expect(heart.rows, isNull);
      expect(again.hasPendingUpload, isTrue);
      // No kind is drawn done before the server answered for the upload.
      expect(again.kinds.value.doneCount, 0);
    });

    test(
      'a restored run is finished by the upload that answers later',
      () async {
        final h = await _harness();
        h.repository.error = TimeoutException('no answer');
        await h.service.connect();
        await h.service.settled;
        final again = h.restart();
        h.repository.error = null;
        h.repository.respond = (request) => IngestResult(
          sessionId: request.sessionId,
          complete: true,
          types: const {
            _hrKey: IngestTypeResult(
              code: _hrKey,
              status: IngestStatus.accepted,
              dropped: 0,
              rows: 5,
            ),
          },
        );

        await again.retryLastUpload();

        expect(h.traceLines, contains(contains('trigger=retry_upload')));
        final heart = again.kinds.value.entryOf(SyncKind.heartRate);
        expect(heart.status, SyncKindStatus.done);
        expect(heart.rows, 5);
        expect(heart.lastGoodAt, h.now);
      },
    );

    test('a strap drop fails the kind being pulled and says so', () async {
      final h = await _harness();
      final drop = _everyType(TypeFetchOutcome.complete);
      drop[0x2C] = _result(const [], outcome: TypeFetchOutcome.disconnected);
      h.session.results = drop;

      final outcome = await h.service.connect() as SyncFailed;

      expect(outcome.cause, SyncFailureCause.linkDropped);
      expect(h.traceLines.last, contains('reason=link_dropped'));
      expect(
        h.traceLines.firstWhere((line) => line.contains('kind=0x2C')),
        contains('outcome=failed'),
      );
      final kinds = h.service.kinds.value;
      expect(entryOf(h, SyncKind.strapStats).status, SyncKindStatus.failed);
      expect(
        entryOf(h, SyncKind.strapStats).fetchOutcome,
        TypeFetchOutcome.disconnected,
      );
      expect(kinds.doneCount, greaterThan(0));
      expect(entryOf(h, SyncKind.otherData).status, SyncKindStatus.waiting);
    });

    test('a workout on the strap is a busy strap', () async {
      final h = await _harness();
      h.session.failure = BandFailure.workoutRunning;

      final outcome = await h.service.connect() as SyncFailed;

      expect(outcome.cause, SyncFailureCause.bandBusy);
      expect(outcome.heldBy, isNull);
      expect(h.traceLines.last, contains('reason=band_busy'));
    });

    test('a sync refused by another strap operation is a busy strap', () async {
      final h = await _harness();
      final live = await h.band.open(BandSessionOp.liveHr);

      final outcome = await h.service.connect() as SyncFailed;

      expect(outcome.cause, SyncFailureCause.bandBusy);
      expect(outcome.message, 'Stop live HR before syncing');
      expect(outcome.heldBy, BandSessionOp.liveHr);
      expect(h.traceLines.last, contains('reason=busy'));
      live.release();
      expect(_op(h), BandSessionOp.none);
    });

    test('a health settings failure says so', () async {
      final h = await _harness();
      h.reconcile = (_) async =>
          throw const HealthConfigError('read failed', requiresReconnect: true);

      final outcome = await h.service.connect() as SyncFailed;

      expect(outcome.cause, SyncFailureCause.strapSettings);
      expect(h.traceLines.last, contains('reason=settings'));
    });
  });

  group('blocked and waiting uploads', () {
    const conflict = ApiException(
      type: ApiFailureType.conflict,
      path: '/api/ingest',
      statusCode: 409,
      code: 'ingest_conflict',
    );

    ApiException rateLimited(String retryAfter) => ApiException(
      type: ApiFailureType.rateLimited,
      path: '/api/ingest',
      statusCode: 429,
      code: 'rate_limited',
      retryAfter: retryAfter,
    );

    test(
      'a 409 blocks the upload with the server code and keeps its bytes',
      () async {
        final h = await _harness();
        h.repository.error = conflict;

        final outcome = await h.service.connect() as SyncFailed;
        await h.service.settled;

        expect(outcome.blockedCode, 'ingest_conflict');
        expect(outcome.message, contains('session'));
        expect(h.service.hasPendingUpload, isFalse);
        final summary = h.service.pendingSummary.value;
        expect(summary.blockedParts, 1);
        expect(summary.blockedBytes, h.repository.requests.single.body.length);
        expect(summary.blockedCode, 'ingest_conflict');
        expect(h.service.nextUploadTryAt.value, isNull);

        final again = h.restart();
        await again.restorePending();
        expect(again.hasPendingUpload, isFalse);
        expect(again.pendingSummary.value, summary);
      },
    );

    test(
      'a later sync makes a new session and the blocked bytes stay',
      () async {
        final h = await _harness();
        h.repository.error = conflict;
        await h.service.connect();
        final blockedSession = h.repository.requests.single.sessionId;
        h.repository.error = null;

        final outcome = await h.service.connect();
        await h.service.settled;

        expect(outcome, isA<SyncAccepted>());
        expect(h.repository.requests, hasLength(2));
        expect(h.repository.requests[1].sessionId, isNot(blockedSession));
        expect(h.service.pendingSummary.value.blockedParts, 1);
        expect(h.service.hasPendingUpload, isFalse);
        expect(h.metadata.data, isNotEmpty);
      },
    );

    test(
      'a 429 with Retry-After in seconds holds automatic sends, across a restart',
      () async {
        final h = await _harness();
        h.repository.error = rateLimited('3600');

        await h.service.connect();

        expect(
          h.service.nextUploadTryAt.value,
          h.now.add(const Duration(hours: 1)),
        );
        await h.service.settled;
        final again = h.restart();
        h.repository.error = null;
        h.now = h.now.add(const Duration(minutes: 16));
        await again.scheduleAutoConnect();
        expect(h.repository.requests, hasLength(1));
        expect(again.hasPendingUpload, isTrue);

        h.now = h.now.add(const Duration(minutes: 46));
        await again.scheduleAutoConnect();

        expect(h.repository.requests, hasLength(2));
        expect(h.repository.requests[1].body, h.repository.requests[0].body);
        expect(again.hasPendingUpload, isFalse);
        expect(again.nextUploadTryAt.value, isNull);
      },
    );

    test('a 429 with an HTTP date waits until that date', () async {
      final h = await _harness();
      final until = h.now.add(const Duration(hours: 2));
      h.repository.error = rateLimited(HttpDate.format(until));

      await h.service.connect();

      expect(h.service.nextUploadTryAt.value, until);
    });

    test('Upload now still sends while the wait is running', () async {
      final h = await _harness();
      h.repository.error = rateLimited('3600');
      await h.service.connect();
      h.repository.error = null;

      final outcome = await h.service.retryLastUpload();

      expect(outcome, isA<SyncAccepted>());
      expect(h.repository.requests, hasLength(2));
      expect(h.service.nextUploadTryAt.value, isNull);
    });

    test(
      '5xx, a timeout and no internet each keep the upload and wait 30 s first',
      () async {
        final errors = <Object>[
          const ApiException(
            type: ApiFailureType.serverError,
            path: '/api/ingest',
            statusCode: 500,
          ),
          TimeoutException('no answer'),
          DioException(
            requestOptions: RequestOptions(path: '/api/ingest'),
            type: DioExceptionType.connectionError,
          ),
        ];
        for (final error in errors) {
          final h = await _harness();
          h.repository.error = error;

          await h.service.connect();

          expect(h.service.hasPendingUpload, isTrue, reason: '$error');
          expect(
            h.service.nextUploadTryAt.value!.difference(h.now),
            const Duration(seconds: 30),
            reason: '$error',
          );
        }
      },
    );

    group('a connection error', () {
      final lookupFailure = DioException(
        requestOptions: RequestOptions(path: '/api/ingest'),
        type: DioExceptionType.connectionError,
        message: 'Failed host lookup: example.test',
      );

      Future<_Harness> failedWith(List<ConnectivityResult> connection) async {
        final h = await _harness();
        h.uploadGate = UploadNetworkGate(
          preferences: UploadPreferencesStorage(testSettings),
          check: () async => connection,
          changes: const Stream.empty(),
        );
        h.service = h.build();
        h.repository.error = lookupFailure;
        return h;
      }

      test(
        'with the phone offline says there is no internet, not API_URL',
        () async {
          final h = await failedWith([ConnectivityResult.none]);

          final outcome = await h.service.connect() as SyncFailed;

          expect(outcome.message, noInternetMessage);
          expect(outcome.message, isNot(contains('You › Server')));
          expect(outcome.hasPendingUpload, isTrue);
          expect(h.service.hasPendingUpload, isTrue);
        },
      );

      test('with the phone online points at the server address', () async {
        final h = await failedWith([ConnectivityResult.wifi]);

        final outcome = await h.service.connect() as SyncFailed;

        expect(outcome.message, contains('You › Server'));
        expect(outcome.message, isNot(contains('No internet')));
      });
    });

    test(
      'the wait doubles to a 30 minute cap and survives a restart',
      () async {
        final h = await _harness();
        h.repository.error = TimeoutException('no answer');
        await h.service.connect();
        final waits = [h.service.nextUploadTryAt.value!.difference(h.now)];
        var service = h.service;
        for (var i = 0; i < 7; i++) {
          if (i == 1) {
            await service.settled;
            service = h.restart();
          }
          await service.retryLastUpload();
          waits.add(service.nextUploadTryAt.value!.difference(h.now));
        }

        expect(waits.map((w) => w.inSeconds), [
          30,
          60,
          120,
          240,
          480,
          960,
          1800,
          1800,
        ]);
        expect(h.repository.requests, hasLength(8));
      },
    );

    test(
      'a mismatched reply keeps the upload and waits before the next try',
      () async {
        final h = await _harness();
        h.repository.respond = (_) =>
            const IngestResult(sessionId: 'another-session', complete: true);

        await h.service.connect();
        await h.service.settled;

        expect(h.service.hasPendingUpload, isTrue);
        expect(h.metadata.data, isNotEmpty);
        expect(h.service.nextUploadTryAt.value, isNotNull);
      },
    );

    test(
      'bytes prepared for another account are not sent and stay saved, blocked',
      () async {
        final h = await _harness();
        h.repository.error = TimeoutException('no answer');
        await h.service.connect();
        h.repository.error = null;
        h.repository.destinationId = 'dest-b';

        final outcome = await h.service.retryLastUpload() as SyncFailed;
        await h.service.settled;

        expect(outcome.blockedCode, destinationChangedCode);
        expect(h.repository.requests, hasLength(1));
        expect(h.service.hasPendingUpload, isFalse);
        expect(h.service.pendingSummary.value.blockedParts, 1);
        expect(h.metadata.data, isNotEmpty);

        expect(await h.service.connect(), isA<SyncAccepted>());
        expect(h.repository.requests, hasLength(2));
        expect(h.repository.requests[1].destination, 'dest-b');
      },
    );

    test('the account guard also stops the automatic resend', () async {
      final h = await _harness();
      h.repository.error = TimeoutException('no answer');
      await h.service.connect();
      h.repository.error = null;
      h.repository.destinationId = 'dest-b';
      h.now = h.now.add(const Duration(hours: 2));

      await h.service.scheduleAutoConnect();

      expect(h.repository.requests, hasLength(1));
      expect(h.service.pendingSummary.value.blockedParts, 1);
    });
  });

  group('the saved retry time wakes the resend', () {
    ApiException rateLimited(String retryAfter) => ApiException(
      type: ApiFailureType.rateLimited,
      path: '/api/ingest',
      statusCode: 429,
      code: 'rate_limited',
      retryAfter: retryAfter,
    );

    /// An upload saved after a failed send whose wait ends ten minutes after
    /// [_Harness.now]. The first app run is stopped, so only restarts act.
    Future<_Harness> waiting({Object? error}) async {
      final h = await _harness(memoryUploads: true);
      h.repository.error = error ?? rateLimited('600');
      await h.service.connect();
      await h.service.settled;
      h.service.onDelete();
      h.repository.error = null;
      return h;
    }

    /// Moves the injected clock and the fake timers together.
    void advance(FakeAsync async, _Harness h, Duration by) {
      h.now = h.now.add(by);
      async.elapse(by);
      async.flushMicrotasks();
    }

    (UploadNetworkGate, List<ConnectivityResult>) gateFor(
      _Harness h, {
      required ConnectivityResult connection,
      bool wifiOnly = true,
      bool afterSync = true,
    }) {
      final preferences = UploadPreferencesStorage(testSettings);
      preferences.wifiOnly.value = wifiOnly;
      preferences.afterSync.value = afterSync;
      final current = [connection];
      final gate = UploadNetworkGate(
        preferences: preferences,
        check: () async => [...current],
        changes: const Stream.empty(),
      );
      h.uploadGate = gate;
      return (gate, current);
    }

    test(
      'a Retry-After of zero backs off instead of resending at once',
      () async {
        final h = await _harness();
        h.repository.error = rateLimited('0');

        await h.service.connect();

        expect(
          h.service.nextUploadTryAt.value!.difference(h.now),
          const Duration(seconds: 30),
        );
      },
    );

    test(
      'a restart before the wait ends sends once when it ends and never reads the strap',
      () async {
        final h = await waiting();
        final connects = h.session.connects;
        final coverageReads = h.coverageFetches;
        fakeAsync((async) {
          final again = h.restart();
          h.now = h.now.add(const Duration(minutes: 5));
          unawaited(again.scheduleAutoConnect());
          async.flushMicrotasks();
          expect(h.repository.requests, hasLength(1));
          expect(again.hasPendingUpload, isTrue);

          advance(async, h, const Duration(minutes: 4, seconds: 59));
          expect(h.repository.requests, hasLength(1));

          advance(async, h, const Duration(seconds: 1));
          expect(h.repository.requests, hasLength(2));
          expect(
            h.repository.requests[1].sessionId,
            h.repository.requests[0].sessionId,
          );
          expect(h.repository.requests[1].body, h.repository.requests[0].body);
          expect(again.hasPendingUpload, isFalse);
          expect(again.nextUploadTryAt.value, isNull);

          advance(async, h, const Duration(hours: 2));
          expect(h.repository.requests, hasLength(2));
        });
        expect(h.session.connects, connects);
        expect(h.coverageFetches, coverageReads);
      },
    );

    test(
      'a restart after the wait ended sends once at start and no wake-up repeats it',
      () async {
        final h = await waiting();
        fakeAsync((async) {
          final again = h.restart();
          h.now = h.now.add(const Duration(minutes: 11));
          unawaited(again.scheduleAutoConnect());
          async.flushMicrotasks();
          expect(h.repository.requests, hasLength(2));

          advance(async, h, const Duration(hours: 2));
          expect(h.repository.requests, hasLength(2));
        });
      },
    );

    test(
      'a failed wake-up send waits its backoff, sends again once, and never loops',
      () async {
        final h = await waiting();
        fakeAsync((async) {
          final again = h.restart();
          h.repository.error = TimeoutException('no answer');
          unawaited(again.scheduleAutoConnect());
          async.flushMicrotasks();

          advance(async, h, const Duration(minutes: 10));
          expect(h.repository.requests, hasLength(2));
          expect(
            again.nextUploadTryAt.value!.difference(h.now),
            const Duration(seconds: 30),
          );

          advance(async, h, const Duration(seconds: 29));
          expect(h.repository.requests, hasLength(2));

          h.repository.error = null;
          advance(async, h, const Duration(seconds: 1));
          expect(h.repository.requests, hasLength(3));
          expect(again.hasPendingUpload, isFalse);

          advance(async, h, const Duration(hours: 1));
          expect(h.repository.requests, hasLength(3));
        });
      },
    );

    test(
      'Wi-Fi only on mobile data holds the due send until Wi-Fi arrives, then sends once',
      () async {
        final h = await waiting();
        final (gate, connection) = gateFor(
          h,
          connection: ConnectivityResult.mobile,
        );
        fakeAsync((async) {
          final again = h.restart();
          unawaited(again.scheduleAutoConnect());
          async.flushMicrotasks();

          advance(async, h, const Duration(minutes: 10));
          advance(async, h, const Duration(hours: 2));
          expect(h.repository.requests, hasLength(1));
          expect(again.hasPendingUpload, isTrue);

          connection
            ..clear()
            ..add(ConnectivityResult.wifi);
          unawaited(gate.refresh());
          async.flushMicrotasks();

          expect(h.repository.requests, hasLength(2));
          expect(h.repository.requests[1].body, h.repository.requests[0].body);
          expect(again.hasPendingUpload, isFalse);

          advance(async, h, const Duration(hours: 1));
          expect(h.repository.requests, hasLength(2));
        });
      },
    );

    test('upload after sync off keeps the due upload for Upload now', () async {
      final h = await waiting();
      final (gate, connection) = gateFor(
        h,
        connection: ConnectivityResult.wifi,
        afterSync: false,
      );
      fakeAsync((async) {
        final again = h.restart();
        unawaited(again.scheduleAutoConnect());
        async.flushMicrotasks();

        advance(async, h, const Duration(minutes: 10));
        connection
          ..clear()
          ..add(ConnectivityResult.mobile);
        unawaited(gate.refresh());
        async.flushMicrotasks();
        connection
          ..clear()
          ..add(ConnectivityResult.wifi);
        unawaited(gate.refresh());
        async.flushMicrotasks();
        advance(async, h, const Duration(hours: 2));
        expect(h.repository.requests, hasLength(1));
        expect(again.hasPendingUpload, isTrue);

        unawaited(again.retryLastUpload());
        async.flushMicrotasks();
        expect(h.repository.requests, hasLength(2));
        expect(again.hasPendingUpload, isFalse);
      });
    });

    test(
      'a phone offline at the due time sends when a connection returns',
      () async {
        final h = await waiting();
        final (gate, connection) = gateFor(
          h,
          connection: ConnectivityResult.none,
        );
        fakeAsync((async) {
          final again = h.restart();
          unawaited(again.scheduleAutoConnect());
          async.flushMicrotasks();

          advance(async, h, const Duration(minutes: 10));
          advance(async, h, const Duration(hours: 2));
          expect(h.repository.requests, hasLength(1));
          expect(again.hasPendingUpload, isTrue);
          expect(again.nextUploadTryAt.value, isNotNull);

          connection
            ..clear()
            ..add(ConnectivityResult.wifi);
          unawaited(gate.refresh());
          async.flushMicrotasks();

          expect(h.repository.requests, hasLength(2));
          expect(again.hasPendingUpload, isFalse);
        });
      },
    );

    test(
      'bytes for another account are blocked at the due time, not sent',
      () async {
        final h = await waiting();
        fakeAsync((async) {
          final again = h.restart();
          unawaited(again.scheduleAutoConnect());
          async.flushMicrotasks();
          h.repository.destinationId = 'dest-b';

          advance(async, h, const Duration(minutes: 10));

          expect(h.repository.requests, hasLength(1));
          expect(again.hasPendingUpload, isFalse);
          expect(again.pendingSummary.value.blockedParts, 1);
        });
      },
    );

    test('a setup that became pending stops the due send', () async {
      final h = await waiting();
      fakeAsync((async) {
        final again = h.restart();
        unawaited(again.scheduleAutoConnect());
        async.flushMicrotasks();
        unawaited(h.auth.markSetupPending());
        async.flushMicrotasks();

        advance(async, h, const Duration(minutes: 10));

        expect(h.repository.requests, hasLength(1));
        expect(again.hasPendingUpload, isTrue);
      });
    });

    test('closing the service cancels the wake-up', () async {
      final h = await waiting();
      final connects = h.session.connects;
      fakeAsync((async) {
        final again = h.restart();
        unawaited(again.scheduleAutoConnect());
        async.flushMicrotasks();

        again.onDelete();
        advance(async, h, const Duration(hours: 1));

        expect(h.repository.requests, hasLength(1));
      });
      expect(h.session.connects, connects);
    });

    test(
      'Upload now before the due time leaves nothing for the wake-up',
      () async {
        final h = await waiting();
        final connects = h.session.connects;
        fakeAsync((async) {
          final again = h.restart();
          unawaited(again.scheduleAutoConnect());
          async.flushMicrotasks();
          advance(async, h, const Duration(minutes: 5));

          unawaited(again.retryLastUpload());
          async.flushMicrotasks();
          expect(h.repository.requests, hasLength(2));
          expect(again.hasPendingUpload, isFalse);

          advance(async, h, const Duration(hours: 1));
          expect(h.repository.requests, hasLength(2));
        });
        expect(h.session.connects, connects);
      },
    );

    test('a send still running at the due time is not duplicated', () async {
      final h = await waiting();
      fakeAsync((async) {
        final again = h.restart();
        unawaited(again.scheduleAutoConnect());
        async.flushMicrotasks();
        advance(async, h, const Duration(minutes: 5));
        h.repository.gate = Completer<void>();
        unawaited(again.retryLastUpload());
        async.flushMicrotasks();
        expect(h.repository.requests, hasLength(2));

        advance(async, h, const Duration(minutes: 5));
        expect(h.repository.requests, hasLength(2));

        h.repository.gate!.complete();
        async.flushMicrotasks();
        expect(again.hasPendingUpload, isFalse);
        advance(async, h, const Duration(hours: 1));
        expect(h.repository.requests, hasLength(2));
      });
    });

    test(
      'a manual failure replaces the wake-up with its own, which sends once',
      () async {
        final h = await waiting();
        final connects = h.session.connects;
        fakeAsync((async) {
          final again = h.restart();
          unawaited(again.scheduleAutoConnect());
          async.flushMicrotasks();
          advance(async, h, const Duration(minutes: 5));
          h.repository.error = TimeoutException('no answer');
          unawaited(again.retryLastUpload());
          async.flushMicrotasks();
          expect(h.repository.requests, hasLength(2));
          expect(
            again.nextUploadTryAt.value!.difference(h.now),
            const Duration(seconds: 30),
          );

          h.repository.error = null;
          advance(async, h, const Duration(seconds: 30));
          expect(h.repository.requests, hasLength(3));
          expect(again.hasPendingUpload, isFalse);

          advance(async, h, const Duration(hours: 1));
          expect(h.repository.requests, hasLength(3));
        });
        expect(h.session.connects, connects);
      },
    );
  });

  group('one-off workout relink', () {
    final stored = DateTime.utc(2026, 12, 15, 15, 32, 47);
    final workout = DateTime.utc(2026, 12, 8, 15, 28, 54);
    final key = SyncClocksStorage.workoutRelinkDoneKey;

    /// The server holds equal 05/06 marks, as after the phone E2E.
    Future<_Harness> relinkHarness({DateTime? stampDetail}) async {
      final h = await _harness();
      h.now = DateTime.utc(2026, 12, 19, 10);
      h.coverage = () async => SyncCoverage(
        hasData: true,
        types: {for (final c in SyncCoverage.measuredTypeCodes) c: null},
        cursors: {'0x05': stored, '0x06': stored},
      );
      return h;
    }

    /// A strap holding one workout; records each 0x05 START it is asked for.
    List<DateTime> strapWith(_Harness h, DateTime stamp) {
      final asked = <DateTime>[];
      var served = false;
      h.session.results = {};
      h.session.onLink = (link) {
        link.exchange = (code, since) async {
          if (code == 0x05) {
            asked.add(since);
            if (served || since.isAfter(workout)) return _result(const []);
            served = true;
            return (
              raw: _workoutSummary(workout),
              expected: 1,
              outcome: TypeFetchOutcome.complete,
              roundStart: workout,
              roundSegments: const <SyncPageAnchor>[],
            );
          }
          return (
            raw: _workoutDetail(stamp),
            expected: 1,
            outcome: TypeFetchOutcome.complete,
            roundStart: stamp,
            roundSegments: const <SyncPageAnchor>[],
          );
        };
      };
      return asked;
    }

    IngestResult answer(
      SyncUploadRequest request, {
      int unmatched = 0,
      IngestStatus detail = IngestStatus.accepted,
    }) => IngestResult(
      sessionId: request.sessionId,
      complete: true,
      types: {
        '0x05': const IngestTypeResult(
          code: '0x05',
          status: IngestStatus.accepted,
          dropped: 0,
        ),
        '0x06': IngestTypeResult(
          code: '0x06',
          status: detail,
          dropped: 0,
          warnings: [
            if (unmatched > 0)
              'unmatched_workout_detail offset=0 count=$unmatched',
          ],
        ),
      },
    );

    test('reads from history START once and keeps the marks equal', () async {
      final h = await relinkHarness();
      final asked = strapWith(h, workout);
      h.repository.respond = (request) => answer(request);

      await h.service.connect();

      expect(asked.first, historyStart);
      final body = _bodyText(h.repository.requests.single.body);
      final mark = stored.toIso8601String();
      expect(
        RegExp('"cursor":"$mark"').allMatches(body),
        hasLength(2),
        reason: 'both entries carry the stored mark, never below it',
      );
      expect(
        body,
        contains('"workoutTrackId":${workout.millisecondsSinceEpoch ~/ 1000}'),
      );
      expect(testSettings.getString(key), isNotNull);
    });

    test('a set flag resumes from the shared mark less the overlap', () async {
      final h = await relinkHarness();
      await SyncClocksStorage(testSettings).saveWorkoutRelinkDone(h.now);
      final asked = strapWith(h, workout);

      await h.service.connect();

      expect(asked.first, stored.subtract(const Duration(minutes: 60)));
    });

    test(
      'pages the server leaves unmatched still set it; a re-read cannot '
      'link them',
      () async {
        // Phone E2E: two stub pages matched zero-length summaries, which the
        // server drops; it reports those pages unmatched on every re-read.
        final h = await relinkHarness();
        strapWith(h, workout);
        h.repository.respond = (request) => answer(request, unmatched: 2);

        await h.service.connect();

        expect(testSettings.getString(key), isNotNull);
      },
    );

    test('a partial 0x06 receipt leaves the flag unset', () async {
      final h = await relinkHarness();
      strapWith(h, workout);
      h.repository.respond = (request) =>
          answer(request, detail: IngestStatus.partial);

      await h.service.connect();

      expect(testSettings.getString(key), isNull);
    });

    test('a refused upload leaves the flag unset', () async {
      final h = await relinkHarness();
      strapWith(h, workout);
      h.repository.error = Exception('offline');

      await h.service.connect();

      expect(testSettings.getString(key), isNull);
    });
  });

  group('whole-sync clocks', () {
    test(
      'a full success sets the last sync, keeps it across a restart',
      () async {
        final h = await _harness();

        await h.service.connect();

        expect(h.service.lastSyncDone.value, h.now);
        expect(h.service.syncFailingSince.value, isNull);
        expect(
          testSettings.getString(SyncClocksStorage.lastSyncDoneKey),
          h.now.toIso8601String(),
        );
        expect(h.restart().lastSyncDone.value, h.now);
      },
    );

    test('nothing new from a clean fetch is a full success', () async {
      final h = await _harness();
      h.session.results = {};

      await h.service.connect();

      expect(h.service.lastSyncDone.value, h.now);
    });

    test(
      'the failing time is set once, kept through failures, cleared by a success',
      () async {
        final h = await _harness();
        h.repository.error = Exception('offline');
        final first = h.now;

        await h.service.connect();
        h.now = h.now.add(const Duration(hours: 1));
        await h.service.retryLastUpload();

        expect(h.service.syncFailingSince.value, first);
        expect(h.service.lastSyncDone.value, isNull);
        expect(h.restart().syncFailingSince.value, first);

        h.repository.error = null;
        h.now = h.now.add(const Duration(hours: 1));
        await h.service.retryLastUpload();

        expect(h.service.lastSyncDone.value, h.now);
        expect(h.service.syncFailingSince.value, isNull);
        expect(
          testSettings.getString(SyncClocksStorage.failingSinceKey),
          isNull,
        );
      },
    );

    test(
      'a failed fetch is a failure and does not move the last sync',
      () async {
        final h = await _harness();
        await h.service.connect();
        final done = h.now;
        h.now = h.now.add(const Duration(hours: 3));
        await h.session.disconnect();
        h.session.failure = BandFailure.unreachable;

        await h.service.connect();

        expect(h.service.lastSyncDone.value, done);
        expect(h.service.syncFailingSince.value, h.now);
      },
    );

    test(
      'one failed kind keeps the others and does not move the last sync',
      () async {
        final h = await _harness();
        h.session.results = {
          _hr: _result(const [1, 2, 3, 4]),
          _stress: _result(const [], outcome: TypeFetchOutcome.badPage),
        };
        h.repository.respond = (request) => IngestResult(
          sessionId: request.sessionId,
          complete: true,
          types: const {
            _hrKey: IngestTypeResult(
              code: _hrKey,
              status: IngestStatus.accepted,
              dropped: 0,
              rows: 3,
            ),
          },
        );

        final outcome = await h.service.connect();

        expect((outcome as SyncAccepted).partial, isTrue);
        expect(h.service.lastSyncDone.value, isNull);
        expect(h.service.syncFailingSince.value, isNull);
        final kinds = h.service.kinds.value;
        expect(kinds.entryOf(SyncKind.heartRate).status, SyncKindStatus.done);
        expect(kinds.entryOf(SyncKind.heartRate).lastGoodAt, h.now);
        expect(kinds.entryOf(SyncKind.stress).status, SyncKindStatus.failed);
      },
    );

    test('an upload the owner held back is not a failure', () async {
      final h = await _harness();
      final preferences = UploadPreferencesStorage(testSettings);
      preferences.wifiOnly.value = true;
      h.uploadGate = UploadNetworkGate(
        preferences: preferences,
        check: () async => [ConnectivityResult.mobile],
        changes: const Stream.empty(),
      );
      h.service = h.build();
      await h.auth.saveLastFetchAt(h.now.subtract(const Duration(minutes: 16)));

      await h.service.scheduleAutoConnect();

      expect(h.service.hasPendingUpload, isTrue);
      expect(h.service.syncFailingSince.value, isNull);
      expect(h.service.lastSyncDone.value, isNull);
    });
  });

  group('aborted runs', () {
    bool pulling(_Harness h) => h.service.kinds.value.entries.any(
      (e) => e.status == SyncKindStatus.pulling,
    );

    test(
      'a strap that cannot be reached leaves the run idle and no kind pulling',
      () async {
        final h = await _harness();
        h.session.failure = BandFailure.unreachable;

        await h.service.connect();

        expect(h.service.run.value.phase, SyncPhase.idle);
        expect(h.service.run.value.isRunning, isFalse);
        expect(pulling(h), isFalse);
      },
    );

    test(
      'a link that drops mid-fetch leaves the run idle and no kind pulling',
      () async {
        final h = await _harness();
        final drop = _everyType(TypeFetchOutcome.complete);
        drop[0x2C] = _result(const [], outcome: TypeFetchOutcome.disconnected);
        h.session.results = drop;

        final outcome = await h.service.connect() as SyncFailed;

        expect(outcome.cause, SyncFailureCause.linkDropped);
        expect(h.service.run.value.phase, SyncPhase.idle);
        expect(pulling(h), isFalse);
        expect(_op(h), BandSessionOp.none);
      },
    );

    test('a battery cache write failure does not stop the upload', () async {
      final h = await _harness(
        auth: _BatteryFails(store: MemoryStore(), settings: testSettings),
      );

      final outcome = await h.service.connect();

      expect(outcome, isA<SyncAccepted>());
      expect(h.repository.requests, hasLength(1));
      expect(h.service.run.value.phase, SyncPhase.idle);
      expect(pulling(h), isFalse);
      expect(h.service.lastError.value, isNull);
    });
  });

  group('manual sync policy', () {
    test('a manual request 30 s after a success still checks the delta', () async {
      final h = await _harness();
      h.session.results = _everyType(TypeFetchOutcome.complete);
      expect(await h.service.manualSync(), isA<SyncNothingNew>());
      final coverageReads = h.coverageFetches;
      expect(h.repository.requests, isEmpty);

      h.now = h.now.add(const Duration(seconds: 30));
      // The link stays open after the first run; change its results in place.
      h.session.results[_hr] = _result(const [5, 6, 7]);
      final outcome = await h.service.manualSync();

      expect(outcome, isA<SyncAccepted>());
      expect(h.repository.requests, hasLength(1));
      expect(h.coverageFetches, coverageReads + 1);
      expect(
        h.traceLines.where((line) => line.contains('trigger=manual')),
        hasLength(2),
      );
    });

    test('concurrent manual requests share one run', () async {
      final h = await _harness();
      h.repository.gate = Completer<void>();
      final first = h.service.manualSync();
      await h.repository.started.future;
      final second = h.service.manualSync();
      h.repository.gate!.complete();

      expect(await first, isA<SyncAccepted>());
      expect(await second, same(await first));
      expect(
        h.traceLines.where((line) => line.contains('event=run_start')),
        hasLength(1),
      );
      expect(h.repository.requests, hasLength(1));
    });

    test(
      'a manual request during an automatic run waits, then checks the delta',
      () async {
        final h = await _harness();
        await h.auth.saveLastFetchAt(
          h.now.subtract(const Duration(minutes: 16)),
        );
        h.repository.gate = Completer<void>();
        final automatic = h.service.scheduleAutoConnect();
        await h.repository.started.future;
        final manual = h.service.manualSync();
        h.repository.gate!.complete();
        await automatic;

        expect(await manual, isA<SyncAccepted>());
        final starts = h.traceLines
            .where((line) => line.contains('event=run_start'))
            .toList();
        expect(starts, hasLength(2));
        expect(starts[0], contains('trigger=automatic'));
        expect(starts[1], contains('trigger=manual'));
        expect(h.repository.requests, hasLength(2));
        expect(_op(h), BandSessionOp.none);
      },
    );

    test('Bluetooth off arms one run and resumes when it is on', () async {
      final radio = FakeBandRadio(BandRadioState.off);
      final h = await _harness(radio: radio);

      final refused = await h.service.manualSync();

      expect(refused, isA<SyncFailed>());
      expect((refused as SyncFailed).cause, SyncFailureCause.bluetoothOff);
      expect(h.service.run.value.outcome, isNull);
      expect(h.traceLines.last, contains('reason=radio_off'));
      expect(h.coverageFetches, 0);
      expect(h.session.connects, 0);

      final ended = Completer<void>();
      final listening = h.service.run.listen((run) {
        if (run.hasEnded && !ended.isCompleted) ended.complete();
      });
      addTearDown(listening.cancel);
      radio.emit(BandRadioState.ready);
      await ended.future;

      expect(h.service.run.value.outcome, isA<SyncAccepted>());
      expect(h.coverageFetches, 1);
      expect(h.repository.requests, hasLength(1));
    });

    test('a missing permission is explained and stays retryable', () async {
      final radio = FakeBandRadio(BandRadioState.permissionMissing);
      final h = await _harness(radio: radio);

      final refused = await h.service.manualSync();

      expect(refused, isA<SyncFailed>());
      expect(
        (refused as SyncFailed).cause,
        SyncFailureCause.permissionMissing,
      );
      expect(refused.message, contains('Allow Nearby'));
      expect(h.traceLines.last, contains('reason=permission_missing'));
      expect(h.repository.requests, isEmpty);

      radio.state = BandRadioState.ready;
      expect(await h.service.manualSync(), isA<SyncAccepted>());
    });

    test('a cancelled connect releases the lease and keeps pairing', () async {
      final h = await _harness();
      h.session.connectStarted = Completer<void>();
      h.session.connectGate = Completer<void>();

      final running = h.service.manualSync();
      await h.session.connectStarted!.future;
      expect(_op(h), BandSessionOp.sync);
      await h.band.disconnect();
      h.session.connectGate!.complete();
      final outcome = await running;

      expect(outcome, isA<SyncFailed>());
      final failed = outcome as SyncFailed;
      expect(failed.cause, SyncFailureCause.cancelled);
      expect(failed.message, contains('interrupted'));
      expect(_op(h), BandSessionOp.none);
      expect(await h.auth.hasKey(), isTrue);
      expect(await h.auth.readMac(), 'AA:BB:CC:DD:EE:FF');
    });

    test('a dismissed Bluetooth request never runs', () async {
      final radio = FakeBandRadio(BandRadioState.off);
      final h = await _harness(radio: radio);
      await h.service.manualSync();

      h.service.cancelManualResume();
      radio.emit(BandRadioState.ready);
      await pumpEventQueue();

      expect(h.coverageFetches, 0);
      expect(h.repository.requests, isEmpty);
      expect(h.session.connects, 0);
    });

    test(
      'an explicit disconnect during a fetch releases the lease, keeps pairing',
      () async {
        final h = await _harness();
        final gate = Completer<void>();
        final fetchStarted = Completer<void>();
        h.session.onLink = (link) {
          link.fetchGate = gate.future;
          link.onFetch = (_) {
            if (!fetchStarted.isCompleted) fetchStarted.complete();
          };
        };

        final running = h.service.manualSync();
        await fetchStarted.future;
        expect(_op(h), BandSessionOp.sync);
        await h.band.disconnect();
        gate.complete();
        final outcome = await running;

        expect(outcome, isA<SyncFailed>());
        expect((outcome as SyncFailed).cause, SyncFailureCause.linkDropped);
        expect(_op(h), BandSessionOp.none);
        expect(await h.auth.hasKey(), isTrue);
        expect(await h.auth.readMac(), 'AA:BB:CC:DD:EE:FF');
        expect(h.service.hasPendingUpload, isFalse);
        expect(h.repository.requests, isEmpty);
      },
    );

    test('a refused manual request keeps the saved upload for Retry', () async {
      final radio = FakeBandRadio(BandRadioState.ready);
      final h = await _harness(radio: radio);
      h.repository.error = TimeoutException('no answer');
      await h.service.connect();
      expect(h.service.hasPendingUpload, isTrue);

      radio.state = BandRadioState.off;
      final refused = await h.service.manualSync();
      expect((refused as SyncFailed).cause, SyncFailureCause.bluetoothOff);
      expect(h.service.hasPendingUpload, isTrue);
      final saved = await h.store.load();
      expect(saved, isNotEmpty);

      h.repository.error = null;
      radio.state = BandRadioState.ready;
      expect(await h.service.manualSync(), isA<SyncAccepted>());
      expect(h.service.hasPendingUpload, isFalse);
    });

    test(
      'an automatic run that starts during the radio read is joined, not refused',
      () async {
        final radio = _GatedRadio(BandRadioState.ready);
        final h = await _harness(radio: radio);
        await h.auth.saveLastFetchAt(
          h.now.subtract(const Duration(minutes: 16)),
        );
        radio.gate = Completer<void>();
        radio.reading = Completer<void>();
        final manual = h.service.manualSync();
        await radio.reading!.future;

        h.repository.gate = Completer<void>();
        final automatic = h.service.scheduleAutoConnect();
        await h.repository.started.future;
        radio.gate!.complete();
        await pumpEventQueue();
        radio.gate = null;
        h.repository.gate!.complete();
        await automatic;
        final outcome = await manual;

        expect(outcome, isA<SyncAccepted>());
        expect(h.service.lastError.value, isNull);
        final starts = h.traceLines
            .where((line) => line.contains('event=run_start'))
            .toList();
        expect(starts, hasLength(2));
        expect(starts[0], contains('trigger=automatic'));
        expect(starts[1], contains('trigger=manual'));
        expect(h.repository.requests, hasLength(2));
      },
    );

    test(
      'a Bluetooth refusal never opens a trace over a run that started in the gap',
      () async {
        final radio = _GatedRadio(BandRadioState.ready);
        final h = await _harness(radio: radio);
        await h.auth.saveLastFetchAt(
          h.now.subtract(const Duration(minutes: 16)),
        );
        radio.gate = Completer<void>();
        radio.reading = Completer<void>();
        final manual = h.service.manualSync();
        await radio.reading!.future;

        h.repository.gate = Completer<void>();
        final automatic = h.service.scheduleAutoConnect();
        await h.repository.started.future;
        radio.gate!.complete();
        await pumpEventQueue();
        radio.gate = null;
        // The phone's radio goes off while the run is in flight: the manual
        // request rereads it once the run ends.
        radio.state = BandRadioState.off;
        h.repository.gate!.complete();
        await automatic;
        final refused = await manual;

        expect((refused as SyncFailed).cause, SyncFailureCause.bluetoothOff);
        final firstRun = h.traceLines
            .where((line) => line.startsWith('sync run=1 '))
            .toList();
        expect(
          firstRun.last,
          contains('event=run_end outcome=accepted'),
          reason: 'the in-flight run closes its own trace',
        );
        expect(
          h.traceLines.where((line) => line.contains('reason=radio_off')),
          hasLength(1),
        );
        expect(
          h.traceLines.indexWhere((line) => line.contains('radio_off')),
          greaterThan(h.traceLines.indexOf(firstRun.last)),
          reason: 'the refusal is traced after the run it waited for',
        );
        expect(h.service.lastError.value, contains('Bluetooth'));
      },
    );

    test(
      'turning Bluetooth on with the radio still off arms one run',
      () async {
        final radio = _GatedRadio(BandRadioState.off);
        final h = await _harness(radio: radio);

        final answer = await h.service.turnBluetoothOnAndSync();

        expect((answer as SyncFailed).cause, SyncFailureCause.bluetoothOff);
        expect(radio.turnOns, 1);
        expect(h.repository.requests, isEmpty);
        expect(h.coverageFetches, 0);

        final ended = Completer<void>();
        final listening = h.service.run.listen((run) {
          if (run.hasEnded && !ended.isCompleted) ended.complete();
        });
        addTearDown(listening.cancel);
        radio.emit(BandRadioState.ready);
        await ended.future;
        await pumpEventQueue();

        expect(
          h.traceLines.where((line) => line.contains('event=run_start')),
          hasLength(1),
          reason: 'the armed resume is the only run',
        );
        expect(h.repository.requests, hasLength(1));
        expect(radio.listeners, 0);
      },
    );

    test('turning Bluetooth on with the radio already on runs once', () async {
      final radio = _GatedRadio(BandRadioState.off)
        ..afterTurnOn = BandRadioState.ready;
      final h = await _harness(radio: radio);

      final outcome = await h.service.turnBluetoothOnAndSync();
      radio.emit(BandRadioState.ready);
      await pumpEventQueue();

      expect(outcome, isA<SyncAccepted>());
      expect(
        h.traceLines.where((line) => line.contains('event=run_start')),
        hasLength(1),
        reason: 'the ready signal after the request starts no second run',
      );
      expect(h.repository.requests, hasLength(1));
      expect(radio.listeners, 0);
    });

    test('a real run exports every trace line unwithheld', () async {
      final h = await _harness();
      h.coverage = () async => throw StateError('offline');
      await h.service.manualSync();
      h.coverage = () async => const SyncCoverage(hasData: false, types: {});
      h.session.results = _everyType(TypeFetchOutcome.complete);
      h.session.results[_hr] = _result(const [5, 6, 7]);
      h.repository.error = const ApiException(
        type: ApiFailureType.redirect,
        path: '/ingest',
        statusCode: 302,
      );
      await h.service.manualSync();

      expect(h.traceLines, isNotEmpty);
      for (final line in h.traceLines) {
        final summary = safeLogSummary(
          LogRecord(
            at: DateTime.utc(2026, 12, 19),
            message: '[sync] $line',
            level: LogLevel.info,
          ),
        );
        expect(summary, startsWith('[sync] run='), reason: line);
        expect(summary, isNot(contains('withheld')), reason: line);
      }
      expect(
        h.traceLines.any((line) => line.contains('reason=redirect')),
        isTrue,
      );
      expect(
        h.traceLines.any(
          (line) => line.contains('reason=coverage_unavailable'),
        ),
        isTrue,
      );
    });

    test('a failed raw-only read is not an empty delta', () async {
      final h = await _harness();
      h.session.results = {
        _rawOnly: _result(const [], outcome: TypeFetchOutcome.refused),
      };

      final outcome = await h.service.manualSync();

      expect(outcome, isA<SyncFailed>());
      final failed = outcome as SyncFailed;
      expect(failed.message, contains('No data'));
      expect(failed.missingTypes, contains('0x26'));
      expect(h.traceLines.last, contains('reason=no_data'));
      expect(h.traceLines.last, contains('missing=0x26'));
      expect(h.traceLines.last, isNot(contains('nothing_new')));
      expect(h.repository.requests, isEmpty);
    });
  });
}

/// A workout summary page the pair parser reads: one exercise at [trackId].
Uint8List _workoutSummary(DateTime trackId) {
  final meta = <int>[
    0x08,
    ..._workoutVarint(trackId.millisecondsSinceEpoch ~/ 1000),
    0x18,
    92,
  ];
  final exercise = <int>[0x08, ..._workoutVarint(1800)];
  return Uint8List.fromList([
    0x00,
    0x80,
    0x0a,
    0x03,
    0x32,
    0x2e,
    0x31,
    0x12,
    meta.length,
    ...meta,
    0x3a,
    exercise.length,
    ...exercise,
  ]);
}

/// The detail page for the workout at [timestamp].
Uint8List _workoutDetail(DateTime timestamp) {
  final millis = timestamp.millisecondsSinceEpoch;
  return Uint8List.fromList([
    0x01,
    0x0c,
    0x70,
    0x73,
    0x6d,
    0x68,
    for (var index = 0; index < 6; index++) (millis >> (8 * index)) & 0xff,
    0x00,
    0x00,
    0x08,
    0x03,
  ]);
}

List<int> _workoutVarint(int value) {
  final out = <int>[];
  var remaining = value;
  while (remaining >= 0x80) {
    out.add((remaining & 0x7f) | 0x80);
    remaining >>= 7;
  }
  out.add(remaining);
  return out;
}

class _BatteryFails extends AuthKeyStorage {
  _BatteryFails({required super.store, required super.settings});

  @override
  Future<void> saveBattery(int percent) async => throw StateError('battery');
}

class _SaveFails implements PendingUploadStore {
  @override
  Future<List<PendingUpload>> load() async => const [];

  @override
  Future<void> save(List<PendingUpload> parts) async =>
      throw const FileSystemException('disk full');

  @override
  Future<void> clear() async {}
}

class _LoadFails implements PendingUploadStore {
  @override
  Future<List<PendingUpload>> load() async => throw StateError('locked');

  @override
  Future<void> save(List<PendingUpload> parts) async {}

  @override
  Future<void> clear() async {}
}
