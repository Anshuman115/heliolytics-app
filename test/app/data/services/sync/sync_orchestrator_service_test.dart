import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/core/utils/error_messages.dart';
import 'package:heliolytics/app/data/models/ingest_result.dart';
import 'package:heliolytics/app/data/models/sync_coverage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/services/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/app/data/services/strap/health_config/health_config_service.dart';
import 'package:heliolytics/app/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/app/data/services/strap/link/band_link.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/sync/cloud_sync_repository.dart';
import 'package:heliolytics/app/data/services/sync/ingest_request_encoder.dart';
import 'package:heliolytics/app/data/services/sync/pending_upload.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/data/services/sync/sync_window.dart';

import '../../../../support/memory_store.dart';
import '../../../../support/fake_band_radio.dart';
import '../../../../support/fake_band_scanner.dart';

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
  for (final type in productionRecordTypes) type.code: _result(const [], outcome: outcome),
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
  bool ready = true;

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
  }) async {
    sinceByCode[code] = since;
    onFetch?.call(code);
    if (throwOn.contains(code)) throw StateError('code $code failed');
    fetched = true;
    return results[code] ?? _result(const []);
  }

  @override
  Future<TypeFetchResult> fetchExchange(
    int code,
    DateTime since, {
    required Duration timeLeft,
  }) => fetchCode(code, since, timeLeft: timeLeft);
}

class _FakeSession extends BandSession {
  int connects = 0;
  BandFailure? failure;
  Map<int, TypeFetchResult> results = _oneSession();
  Set<int> throwOn = {};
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
    final f = failure;
    if (f != null) return BandConnectFailed(f);
    final link = current = _FetchLink(results)
      ..throwOn.addAll(throwOn)
      ..endpointListReply = endpointListReply;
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

class _FakeRepository implements CloudSyncRepository {
  final List<SyncUploadRequest> requests = [];
  final Completer<void> started = Completer<void>();
  String? destinationId = 'dest-a';
  Object? error;
  Completer<void>? gate;
  void Function()? onSend;
  _Responder respond = (request) =>
      IngestResult(sessionId: request.sessionId, complete: true);

  @override
  Future<String?> destination() async => destinationId;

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
  _Harness({AuthKeyStorage? auth, this.encoder})
    : auth = auth ?? AuthKeyStorage(store: MemoryStore());

  final IngestRequestEncoder? encoder;
  late SyncOrchestratorService service;
  late final BandSessionService band;
  final _FakeSession session = _FakeSession();
  final AuthKeyStorage auth;
  final _FakeRepository repository = _FakeRepository();
  final PendingUploadInvalidation invalidation = PendingUploadInvalidation();
  int afterUploads = 0;
  Object? afterUploadError;
  int coverageFetches = 0;
  bool apiConfigured = true;
  DateTime now = DateTime.utc(2026, 12, 10, 9);
  Future<HealthConfigSnapshot> Function(BandLink link) reconcile = (_) async =>
      _snapshot;
  Future<SyncCoverage> Function() coverage = () async =>
      throw StateError('no coverage');

  _FetchLink get link => session.current!;
}

Future<_Harness> _harness({
  bool paired = true,
  AuthKeyStorage? auth,
  IngestRequestEncoder? encoder,
}) async {
  final h = _Harness(auth: auth, encoder: encoder);
  if (paired) {
    await h.auth.save('0102030405060708090a0b0c0d0e0f10');
    await h.auth.saveMac('AA:BB:CC:DD:EE:FF');
  }
  h.band = BandSessionService(
    session: h.session,
    auth: h.auth,
    radio: FakeBandRadio(),
    scanner: FakeBandScanner(),
  );
  h.service = SyncOrchestratorService(
    band: h.band,
    auth: h.auth,
    apiConfigured: () async => h.apiConfigured,
    reconcileWithinSession: (link) => h.reconcile(link),
    fetchCoverage: () {
      h.coverageFetches++;
      return h.coverage();
    },
    repository: () => h.repository,
    afterUpload: () async {
      final error = h.afterUploadError;
      if (error != null) throw error;
      h.afterUploads++;
    },
    invalidation: h.invalidation,
    encoder: h.encoder,
    now: () => h.now,
    delay: (_) async {},
  );
  return h;
}

BandSessionOp _op(_Harness h) => h.band.snapshot.value.activeOp;

Uint8List endpointReply(List<int> endpoints) => Uint8List.fromList([
  0x04,
  endpoints.length,
  0x00,
  for (final endpoint in endpoints) ...[
    endpoint & 0xff,
    endpoint >> 8,
    0x00,
  ],
]);

String _bodyText(Uint8List body) => latin1.decode(
  body,
  allowInvalid: true,
);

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
      expect(h.repository.requests.single.contentType, contains('multipart/form-data'));
      expect(_bodyText(h.repository.requests.single.body), contains('0x01_raw.bin'));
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

  test('a list without 0x0048 or 0x0049 still asks every record type', () async {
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
  });

  test('a run reports fetch progress then upload progress', () async {
    final h = await _harness();
    final fetchProgress = <int>[];
    DateTime? startedAtFetch;
    h.session.onLink = (link) => link.onFetch = (code) {
      fetchProgress.add(h.service.run.value.progressPct);
      startedAtFetch ??= h.service.run.value.startedAt;
    };
    int? uploadProgress;
    h.repository.onSend = () =>
        uploadProgress = h.service.run.value.progressPct;

    await h.service.connect();

    expect(fetchProgress, isNotEmpty);
    expect(fetchProgress.every((pct) => pct >= 0 && pct < 80), isTrue);
    expect(startedAtFetch, h.now);
    expect(uploadProgress, 80);
  });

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

  test('a finished sync writes the strap clock once, after the fetch, on the lease', () async {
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
  });

  test(
    'not configured records the message and never connects; next run clears it',
    () async {
      final h = await _harness();
      h.apiConfigured = false;

      final refused = await h.service.connect();

      expect(refused, isA<SyncFailed>());
      expect((refused as SyncFailed).message, cloudApiNotConfiguredMessage);
      expect(h.service.lastError.value, cloudApiNotConfiguredMessage);
      expect(h.session.connects, 0);

      h.apiConfigured = true;
      await h.service.connect();

      expect(h.service.lastError.value, isNull);
      expect(h.repository.requests, hasLength(1));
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
      expect(h.service.lastError.value, 'Turn off band alerts before syncing');
      alerts.release();

      expect(h.repository.requests, isEmpty);
    },
  );

  test('a second sync while one runs is refused; the first still uploads', () async {
    final h = await _harness();
    final gate = Completer<void>();
    h.reconcile = (_) async {
      await gate.future;
      return _snapshot;
    };

    final first = h.service.connect();
    await Future<void>.delayed(Duration.zero);
    final fetchesBefore = h.coverageFetches;
    final second = await h.service.connect();

    expect((second as SyncFailed).message, 'Wait for the current sync operation to finish');
    expect(h.coverageFetches, fetchesBefore);

    gate.complete();
    expect(await first, isA<SyncAccepted>());

    expect(h.repository.requests, hasLength(1));
    expect(h.service.lastError.value, isNull);
  });

  test('strap drop mid-fetch fails the run without storing a fetch time', () async {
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
  });

  group('run outcomes', () {
    test('one failed type and one valid type upload only the valid bytes', () async {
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
      final body = _bodyText(h.repository.requests.single.body);
      expect(body, contains(productionRecordTypes.firstWhere((t) => t.code == _hr).rawFileName));
      expect(body, isNot(contains('0x13_raw.bin')));
      expect(h.service.lastError.value, isNull);
    });

    test('all types empty is nothing new and uploads nothing', () async {
      final h = await _harness();
      h.session.results = const {};

      final outcome = await h.service.connect();

      expect(outcome, isA<SyncNothingNew>());
      expect(h.repository.requests, isEmpty);
      expect(h.service.lastError.value, isNull);
      expect(await h.auth.readLastFetchAt(), h.now);
    });

    test('all measured types failed is a failed run, not an empty one', () async {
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
    });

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
      h.session.results = {_rawOnly: _result(const [9, 8, 7])};

      final outcome = await h.service.connect();

      expect((outcome as SyncAccepted).partial, isFalse);
    });

    test('a failed raw-only type does not make a measured sync partial', () async {
      final h = await _harness();
      h.session.results = {
        _hr: _result(const [1, 2, 3, 4]),
        _rawOnly: _result(const [], outcome: TypeFetchOutcome.refused),
      };

      final outcome = await h.service.connect();

      expect((outcome as SyncAccepted).partial, isFalse);
      expect(outcome.missingTypes, isEmpty);
    });

    test('a server partial answer is an accepted partial, not success', () async {
      final h = await _harness();
      h.repository.respond = (request) => IngestResult(
        sessionId: request.sessionId,
        complete: false,
        types: const {
          '0x01': IngestTypeResult(code: '0x01', status: IngestStatus.partial, dropped: 2),
        },
      );

      final outcome = await h.service.connect();

      final accepted = outcome as SyncAccepted;
      expect(accepted.partial, isTrue);
      expect(accepted.partialCodes, ['0x01']);
      expect(accepted.message, 'Some data synced');
    });

    test('an unrefreshed cache keeps the accepted result and clears the upload', () async {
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
    });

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
        expect((blocked as SyncFailed).message, 'Wait for the current sync operation to finish');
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

      expect((second as SyncFailed).message, contains('Wait for the current sync'));
      expect(h.repository.requests, hasLength(2));

      h.repository.gate!.complete();
      expect(await first, isA<SyncAccepted>());
      expect(h.repository.requests, hasLength(2));
    });

    test('a timeout retries without the strap with identical bytes and type', () async {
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
      expect(h.repository.requests[1].sessionId, h.repository.requests[0].sessionId);
    });

    test('a 409 is not offered as a retry and a new sync plans a new session', () async {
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
    });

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

    test('a new sync retries the pending upload before fetching again', () async {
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
    });

    test('a Cloud API settings change drops the pending upload', () async {
      final h = await _harness();
      h.repository.error = Exception('offline');
      await h.service.connect();
      expect(h.service.hasPendingUpload, isTrue);

      h.repository.destinationId = 'dest-b';
      h.invalidation.invalidate();

      expect(h.service.hasPendingUpload, isFalse);
      final outcome = await h.service.retryLastUpload();
      expect((outcome as SyncFailed).message, contains('No upload'));
      expect(h.repository.requests, hasLength(1));
    });

    test('a completion after a settings change is not accepted', () async {
      final h = await _harness();
      h.repository.gate = Completer<void>();
      final run = h.service.connect();
      await h.repository.started.future;

      h.invalidation.invalidate();
      h.repository.gate!.complete();

      final outcome = await run as SyncFailed;
      expect(outcome.canRetryUpload, isFalse);
      expect(outcome.recovery, SyncRecovery.openSettings);
      expect(outcome.message, contains('settings changed'));
      expect(h.afterUploads, 0);
      expect(h.service.hasPendingUpload, isFalse);
    });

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

    test('a retry with no pending upload reports it and keeps the error', () async {
      final h = await _harness();

      final outcome = await h.service.retryLastUpload();

      expect((outcome as SyncFailed).message, contains('No upload'));
      expect(h.service.lastError.value, isNull);
      expect(h.repository.requests, isEmpty);
    });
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

    test('a refused part 2 stays pending and the retry sends only part 2', () async {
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
    });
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

    test('a mismatch on a ready link continues with the strap values', () async {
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
    });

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
    test('a failed upload keeps setup pending and a retry clears it', () async {
      final h = await _harness();
      h.repository.error = Exception('offline');

      final outcome = await h.service.startSetupSync();

      expect(outcome, isA<SyncFailed>());
      expect((outcome as SyncFailed).hasPendingUpload, isTrue);
      expect(await h.auth.isSetupPending(), isTrue);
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

    test('any accepted upload clears setup pending, even a partial one', () async {
      final h = await _harness();
      h.repository.respond = (request) =>
          IngestResult(sessionId: request.sessionId, complete: false);
      await h.auth.markSetupPending();

      await h.service.connect();

      expect(await h.auth.isSetupPending(), isFalse);
      expect(h.service.lastError.value, isNull);
    });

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
      for (final since in h.link.sinceByCode.values) {
        expect(since.isAtSameMomentAs(historyStart), isTrue);
      }
      expect(
        h.link.sinceByCode[0x01]!.isAtSameMomentAs(historyStart),
        isTrue,
        reason: 'The first START asks from 2024-01-01',
      );
      expect(h.link.sinceByCode[0x48]!.isAtSameMomentAs(historyStart), isTrue);
    });

    test('a failed first fetch keeps setup pending and the retry fetches all history', () async {
      final auth = AuthKeyStorage(store: MemoryStore());
      final first = await _harness(auth: auth);
      first.session.failure = BandFailure.unreachable;
      await first.service.startSetupSync();
      expect(await auth.isSetupPending(), isTrue);

      final second = await _harness(auth: auth);
      second.coverage = () async => const SyncCoverage(hasData: false, types: {});

      await second.service.connect();

      expect(second.link.sinceByCode, isNotEmpty);
      for (final since in second.link.sinceByCode.values) {
        expect(since.isAtSameMomentAs(historyStart), isTrue);
      }
    });

    test('unavailable coverage falls back to the 20-day window', () async {
      final h = await _harness();
      await h.auth.markSetupPending();

      await h.service.connect();

      final expected = h.now.subtract(
        const Duration(days: initialSyncBackfillDays),
      );
      for (final since in h.link.sinceByCode.values) {
        expect(
          since.difference(expected).abs(),
          lessThan(const Duration(minutes: 1)),
        );
      }
    });

    group('connectForSetup', () {
      test('reads health settings under the strapConfig lease and never uploads', () async {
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
      });

      test('a successful run clears the previous error without uploading', () async {
        final h = await _harness();
        h.apiConfigured = false;
        await h.service.connect();
        expect(h.service.lastError.value, cloudApiNotConfiguredMessage);

        expect(await h.service.connectForSetup(), isTrue);

        expect(h.service.lastError.value, isNull);
      });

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

    test('a failed upload still records the fetch time after the run', () async {
      final h = await _harness();
      h.repository.error = Exception('offline');

      await h.service.connect();

      expect(await h.auth.readLastFetchAt(), h.now);
    });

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

  group('auto-sync skips silently', () {
    Future<void> expectSkipped(_Harness h, {int connects = 0}) async {
      await h.service.scheduleAutoConnect();
      expect(h.session.connects, connects);
      expect(h.repository.requests, isEmpty);
      expect(h.service.lastError.value, isNull);
    }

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

    test('when the API is not configured', () async {
      final h = await _harness();
      h.apiConfigured = false;
      await expectSkipped(h);
    });

    test('within the cooldown', () async {
      final h = await _harness();
      await h.auth.saveLastFetchAt(
        h.now.subtract(const Duration(minutes: 14)),
      );
      await expectSkipped(h);
    });

    test('while an upload is waiting for a retry', () async {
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

  group('auto-sync after the cooldown', () {
    test('runs once the last fetch is older than the cooldown', () async {
      final h = await _harness();
      await h.auth.saveLastFetchAt(
        h.now.subtract(const Duration(minutes: 16)),
      );

      await h.service.scheduleAutoConnect();

      expect(h.repository.requests, hasLength(1));
    });

    test('re-checks setup pending after the delay', () async {
      final h = await _harness();
      final gate = Completer<void>();
      h.service = SyncOrchestratorService(
        band: h.band,
        auth: h.auth,
        apiConfigured: () async => h.apiConfigured,
        reconcileWithinSession: (link) => h.reconcile(link),
        fetchCoverage: () {
          h.coverageFetches++;
          return h.coverage();
        },
        repository: () => h.repository,
        afterUpload: () async => h.afterUploads++,
        invalidation: h.invalidation,
        now: () => h.now,
        delay: (_) => gate.future,
      );
      await h.auth.saveLastFetchAt(
        h.now.subtract(const Duration(minutes: 16)),
      );

      final run = h.service.scheduleAutoConnect();
      await Future<void>.delayed(Duration.zero);
      await h.auth.markSetupPending();
      gate.complete();
      await run;

      expect(h.session.connects, 0);
      expect(h.repository.requests, isEmpty);
    });
  });
}
