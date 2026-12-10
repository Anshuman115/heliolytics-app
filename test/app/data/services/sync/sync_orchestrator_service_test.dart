import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/core/utils/error_messages.dart';
import 'package:heliolytics/app/data/models/ingest_result.dart';
import 'package:heliolytics/app/data/models/sync_coverage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/services/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/app/data/services/strap/health_config/health_config_service.dart';
import 'package:heliolytics/app/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/app/data/services/strap/link/band_link.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/sync/cloud_sync_repository.dart';
import 'package:heliolytics/app/data/services/sync/sync_committer.dart';
import 'package:heliolytics/app/data/services/sync/sync_payload.dart';

import '../../../modules/strap/controllers/strap_health_config_provider_test.dart' show MemoryStore;
import '../../../../support/fake_band_radio.dart';

class _FetchLink extends BandLink {
  _FetchLink(this.outcome) : super((_) {}) {
    batteryPercent = 87;
  }

  bool ready = true;
  TypeFetchOutcome outcome;
  Uint8List? endpointListReply;
  int endpointListReads = 0;
  final Map<int, DateTime> sinceByCode = {};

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
  Future<TypeFetchResult> fetchCode(int code, DateTime since) async {
    sinceByCode[code] = since;
    return (
      raw: Uint8List.fromList([1, 2, 3, 4]),
      expected: 1,
      outcome: outcome,
      roundStart: null,
      roundSegments: const <SyncPageAnchor>[],
    );
  }

  @override
  Future<TypeFetchResult> fetchExchange(int code, DateTime since) async {
    sinceByCode[code] = since;
    return (
      raw: Uint8List(0),
      expected: 0,
      outcome: outcome,
      roundStart: null,
      roundSegments: const <SyncPageAnchor>[],
    );
  }
}

class _FakeSession extends BandSession {
  int connects = 0;
  BandFailure? failure;
  TypeFetchOutcome outcome = TypeFetchOutcome.complete;
  Uint8List? endpointListReply;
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
    return BandConnected(
      current = _FetchLink(outcome)..endpointListReply = endpointListReply,
    );
  }

  @override
  Future<void> disconnect() async {
    final old = current;
    current = null;
    await old?.disconnect();
  }
}

class _FakeRepository implements CloudSyncRepository {
  final List<SyncPayload> payloads = [];
  Object? error;
  IngestResult result = const IngestResult(sessionId: 's', complete: true);

  @override
  Future<IngestResult> uploadPayload(SyncPayload payload) async {
    payloads.add(payload);
    final failure = error;
    if (failure != null) throw failure;
    return result;
  }
}

const _snapshot = HealthConfigSnapshot(
  version: 1,
  spo2AllDay: false,
  sleepBreathing: null,
  spo2LowAlert: 0,
);

class _Harness {
  late final SyncOrchestratorService service;
  late final BandSessionService band;
  final session = _FakeSession();
  final auth = AuthKeyStorage(store: MemoryStore());
  final repository = _FakeRepository();
  int afterUploads = 0;
  int coverageFetches = 0;
  bool apiConfigured = true;
  Future<HealthConfigSnapshot> Function(BandLink link) reconcile = (_) async =>
      _snapshot;
  Future<SyncCoverage> Function() coverage = () async =>
      throw StateError('no coverage');

  _FetchLink get link => session.current!;
}

Future<_Harness> _harness({bool paired = true}) async {
  final h = _Harness();
  if (paired) {
    await h.auth.save('0102030405060708090a0b0c0d0e0f10');
    await h.auth.saveMac('AA:BB:CC:DD:EE:FF');
  }
  h.band = BandSessionService(
    session: h.session,
    auth: h.auth,
    radio: FakeBandRadio(),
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
    afterUpload: () async => h.afterUploads++,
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

void main() {
  test(
    'manual sync uploads the session and stores battery and fetch time',
    () async {
      final h = await _harness();

      await h.service.connect();

      expect(h.repository.payloads, hasLength(1));
      final payload = h.repository.payloads.single;
      expect(payload.session.deviceMac, 'AA:BB:CC:DD:EE:FF');
      expect(payload.catalog.strapConfig, same(_snapshot));
      expect(payload.rawByCode.values, everyElement([1, 2, 3, 4]));
      expect(payload.rawByCode, isNotEmpty);
      expect(await h.auth.readBattery(), 87);
      expect(await h.auth.readLastFetchAt(), isNotNull);
      expect(h.afterUploads, 1);
      expect(h.service.lastError.value, isNull);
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
    expect(h.repository.payloads, hasLength(2));
  });

  test(
    'not configured records the message and never connects; next run clears it',
    () async {
      final h = await _harness();
      h.apiConfigured = false;

      await h.service.connect();

      expect(h.service.lastError.value, cloudApiNotConfiguredMessage);
      expect(h.session.connects, 0);

      h.apiConfigured = true;
      await h.service.connect();

      expect(h.service.lastError.value, isNull);
      expect(h.repository.payloads, hasLength(1));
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

      expect(h.repository.payloads, isEmpty);
    },
  );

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
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await h.service.connect();

      expect(
        h.service.lastError.value,
        'Wait for the current sync operation to finish',
      );
      expect(h.coverageFetches, 0);

      gate.complete();
      await first;

      expect(h.repository.payloads, hasLength(1));
      expect(h.service.lastError.value, isNull);
    },
  );

  test(
    'strap drop mid-fetch fails the run without storing a fetch time',
    () async {
      final h = await _harness();
      h.session.outcome = TypeFetchOutcome.disconnected;

      await h.service.connect();

      expect(
        h.service.lastError.value,
        'Strap disconnected during sync. Reconnect and retry.',
      );
      expect(await h.auth.readLastFetchAt(), isNull);
      expect(h.repository.payloads, isEmpty);
      expect(_op(h), BandSessionOp.none);
    },
  );

  group('health settings', () {
    test('a reconnect-required error stops the run', () async {
      final h = await _harness();
      h.reconcile = (_) async => throw const HealthConfigError(
        'Malformed HEALTH ACK',
        requiresReconnect: true,
      );

      await h.service.connect();

      expect(h.service.lastError.value, 'Malformed HEALTH ACK');
      expect(h.repository.payloads, isEmpty);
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
        expect(h.repository.payloads.single.catalog.strapConfig, same(actual));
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
      expect(h.repository.payloads, isEmpty);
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

  test(
    'a failed upload keeps the payload; retry re-sends it and clears setup',
    () async {
      final h = await _harness();
      h.repository.error = Exception('offline');

      await h.service.startSetupSync(7);

      expect(h.service.lastError.value, 'Upload failed. Sync again and retry.');
      expect(await h.auth.isSetupPending(), isTrue);
      expect(await h.auth.readLastFetchAt(), isNotNull);

      h.repository.error = null;
      final outcome = await h.service.retryLastUpload();

      expect(outcome, isA<Uploaded>());
      expect(h.repository.payloads, hasLength(2));
      expect(h.repository.payloads[1], same(h.repository.payloads[0]));
      expect(h.service.lastError.value, isNull);
      expect(await h.auth.isSetupPending(), isFalse);
      expect(h.afterUploads, 1);

      final again = await h.service.retryLastUpload();

      expect(again, isA<UploadFailed>());
      expect((again as UploadFailed).error, isA<StateError>());
      expect(h.service.lastError.value, isNull);
    },
  );

  test(
    'any accepted upload clears setup pending, even a partial one',
    () async {
      final h = await _harness();
      h.repository.result = const IngestResult(sessionId: 's', complete: false);
      await h.auth.markSetupPending();

      await h.service.connect();

      expect(await h.auth.isSetupPending(), isFalse);
      expect(h.service.lastError.value, isNull);
    },
  );

  test(
    'setup sync fetches from the chosen range when the backend is empty',
    () async {
      final h = await _harness();
      h.coverage = () async => const SyncCoverage(hasData: false, types: {});

      await h.service.startSetupSync(7);

      final expected = DateTime.now().subtract(const Duration(days: 7));
      expect(h.link.sinceByCode, isNotEmpty);
      for (final since in h.link.sinceByCode.values) {
        expect(
          since.difference(expected).abs(),
          lessThan(const Duration(minutes: 1)),
        );
      }
    },
  );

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
        expect(h.repository.payloads, isEmpty);
        expect(await h.auth.readLastFetchAt(), isNull);
        expect(h.service.lastError.value, isNull);
        expect(_op(h), BandSessionOp.none);
      },
    );

    test(
      'a successful run clears the previous error without uploading',
      () async {
        final h = await _harness();
        h.apiConfigured = false;
        await h.service.connect();
        expect(h.service.lastError.value, cloudApiNotConfiguredMessage);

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

  group('auto-sync skips silently', () {
    Future<void> expectSkipped(_Harness h, {int connects = 0}) async {
      await h.service.scheduleAutoConnect();
      expect(h.session.connects, connects);
      expect(h.repository.payloads, isEmpty);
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
        DateTime.now().subtract(const Duration(minutes: 14)),
      );
      await expectSkipped(h);
    });
  });

  group('auto-sync after the cooldown', () {
    test('runs once the last fetch is older than the cooldown', () async {
      final h = await _harness();
      await h.auth.saveLastFetchAt(
        DateTime.now().subtract(const Duration(minutes: 16)),
      );

      await h.service.scheduleAutoConnect();

      expect(h.repository.payloads, hasLength(1));
    });

    test('re-checks setup pending after the delay', () async {
      final h = await _harness();
      await h.auth.saveLastFetchAt(
        DateTime.now().subtract(const Duration(minutes: 16)),
      );

      final run = h.service.scheduleAutoConnect();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await h.auth.markSetupPending();
      await run;

      expect(h.session.connects, 0);
      expect(h.repository.payloads, isEmpty);
    });
  });

  test('manual sync ignores the cooldown', () async {
    final h = await _harness();
    await h.auth.saveLastFetchAt(DateTime.now());

    await h.service.connect();

    expect(h.repository.payloads, hasLength(1));
  });

  test('the cooldown counts the fetch, not the upload', () async {
    final h = await _harness();
    h.repository.error = Exception('offline');

    await h.service.connect();
    await h.service.scheduleAutoConnect();

    expect(h.repository.payloads, hasLength(1));
  });
}
