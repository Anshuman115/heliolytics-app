import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/data/services/strap/capabilities/strap_advertised_types.dart';
import 'package:heliolytics/data/services/strap/capabilities/strap_feature_bits.dart';
import 'package:heliolytics/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/data/services/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/data/services/strap/probe/probe_entry.dart';
import 'package:heliolytics/data/services/sync/dump_status.dart';
import 'package:heliolytics/data/services/sync/sync_fetcher.dart';
import 'package:heliolytics/data/services/sync/sync_payload.dart';
import 'package:heliolytics/data/services/sync/sync_trace.dart';
import 'package:heliolytics/data/services/sync/sync_window_plan.dart';

class FakeBand implements BandLinkPort {
  FakeBand({
    this.bytes = const [],
    this.outcome = TypeFetchOutcome.complete,
    this.segments = const [],
    this.outcomeByCode = const {},
    this.bytesByCode = const {},
    this.expectedByCode = const {},
    this.roundStartByCode = const {},
    this.workoutSteps = const [],
    this.scripted = const {},
    this.onFetch,
    this.roundCursors = const {},
    this.featureBits,
    this.advertised,
    this.probeEntries = const [],
    this.moduleVersions = const {sleepEndpoint: 2},
    this.channelResult,
    this.offeredEndpoints = const {},
    this.replies = const {},
  });

  /// Module versions by endpoint; a module not listed reads as version 0.
  /// The default runs 0x42 (sleep version 2) and skips the PAI channel job.
  final Map<int, int> moduleVersions;

  /// What a channel job answers; null means no reply (timed out).
  final ChannelJobResult? channelResult;

  /// Endpoints the strap lists beyond the ones every test reads.
  final Set<int> offeredEndpoints;

  /// Channel job answers by `(endpoint, op)`, over [channelResult].
  final Map<(int, int), ChannelJobResult> replies;
  final channelJobs = <({int endpoint, int op, DateTime since})>[];

  /// Types the strap pushed; [onFetch] may add to it mid-sync.
  final pushed = <int>[];

  @override
  bool offersEndpoint(int endpoint) => offeredEndpoints.contains(endpoint);

  @override
  Future<int> moduleVersion(int endpoint) async =>
      moduleVersions[endpoint] ?? 0;

  @override
  Future<ChannelJobResult> runChannelJob(
    int endpoint,
    int op,
    DateTime since,
  ) async {
    channelJobs.add((endpoint: endpoint, op: op, since: since));
    return replies[(endpoint, op)] ??
        channelResult ??
        (reply: Uint8List(0), outcome: TypeFetchOutcome.timedOut);
  }

  @override
  List<int> takePushedTypes() {
    final out = List<int>.of(pushed);
    pushed.clear();
    return out;
  }

  @override
  final List<ProbeEntry> probeEntries;

  @override
  StrapFeatureBits? featureBits;

  /// What [readAdvertisedTypes] answers; null means the query failed.
  StrapAdvertisedTypes? advertised;

  int advertisedReads = 0;

  @override
  Future<StrapAdvertisedTypes?> readAdvertisedTypes() async {
    advertisedReads++;
    return advertised;
  }

  final Map<int, TypeFetchOutcome> outcomeByCode;
  final Map<int, List<int>> bytesByCode;
  final Map<int, int> expectedByCode;

  /// Header time of the first page [fetchCode] reports, by type code.
  final Map<int, DateTime> roundStartByCode;

  final List<int> bytes;
  final TypeFetchOutcome outcome;
  final List<SyncPageAnchor> segments;

  /// Scripted workout exchanges, served in order. Empty means one valid pair
  /// followed by an empty summary page.
  final List<TypeFetchResult> workoutSteps;

  /// Scripted [fetchCode] answers by type code, served in order; an exhausted
  /// script answers empty. A type not listed answers from [bytesByCode].
  final Map<int, List<TypeFetchResult>> scripted;
  final _servedScripted = <int, int>{};

  /// Runs before [fetchCode] answers; the sync limit test moves the clock.
  final void Function(int code)? onFetch;

  /// The `from` time of each round [fetchCode] reports, by type code.
  final Map<int, List<DateTime>> roundCursors;

  final requested = <int>[];
  final windows = <DateTime>[];
  final exchanges = <({int code, DateTime since})>[];
  int _servedWorkoutStep = 0;
  bool _workoutServed = false;

  @override
  Future<TypeFetchResult> fetchCode(
    int code,
    DateTime since, {
    required Duration timeLeft,
    void Function(DateTime cursor)? onCursor,
  }) async {
    requested.add(code);
    windows.add(since);
    onFetch?.call(code);
    roundCursors[code]?.forEach((cursor) => onCursor?.call(cursor));
    final script = scripted[code];
    if (script != null) {
      final at = _servedScripted[code] ?? 0;
      _servedScripted[code] = at + 1;
      return at < script.length
          ? script[at]
          : (
              raw: Uint8List(0),
              expected: 0,
              outcome: TypeFetchOutcome.complete,
              roundStart: null,
              roundSegments: const <SyncPageAnchor>[],
            );
    }
    return (
      raw: Uint8List.fromList(bytesByCode[code] ?? bytes),
      expected: expectedByCode[code] ?? 0,
      outcome: outcomeByCode[code] ?? outcome,
      roundStart: roundStartByCode[code],
      roundSegments: segments,
    );
  }

  @override
  Future<TypeFetchResult> fetchExchange(
    int code,
    DateTime since, {
    required Duration timeLeft,
  }) async {
    exchanges.add((code: code, since: since));
    if (workoutSteps.isNotEmpty) return workoutSteps[_servedWorkoutStep++];
    if (outcome != TypeFetchOutcome.complete) {
      return (
        raw: Uint8List(0),
        expected: 0,
        outcome: outcome,
        roundStart: null,
        roundSegments: const <SyncPageAnchor>[],
      );
    }
    if (code == 0x05) {
      if (_workoutServed) {
        return (
          raw: Uint8List(0),
          expected: 0,
          outcome: TypeFetchOutcome.complete,
          roundStart: null,
          roundSegments: const <SyncPageAnchor>[],
        );
      }
      _workoutServed = true;
      return (
        raw: _summaryBlob(since.add(const Duration(minutes: 5))),
        expected: 1,
        outcome: TypeFetchOutcome.complete,
        roundStart: since,
        roundSegments: const <SyncPageAnchor>[],
      );
    }
    return (
      raw: _detailPage(since.add(const Duration(minutes: 5))),
      expected: 1,
      outcome: TypeFetchOutcome.complete,
      roundStart: since,
      roundSegments: const <SyncPageAnchor>[],
    );
  }

  @override
  int? get batteryPercent => 87;
}

Uint8List _summaryBlob(DateTime trackId) {
  final meta = <int>[
    0x08,
    ..._varint(trackId.millisecondsSinceEpoch ~/ 1000),
    0x18,
    92,
  ];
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
    0x02,
    0x08,
    0x01,
  ]);
}

Uint8List _detailPage(DateTime timestamp) {
  final millis = timestamp.millisecondsSinceEpoch;
  return Uint8List.fromList([
    0x01,
    0x0c,
    0x70,
    0x73,
    0x6d,
    0x68,
    for (var index = 0; index < 6; index++) (millis >> (8 * index)) & 0xff,
  ]);
}

List<int> _varint(int value) {
  final out = <int>[];
  var remaining = value;
  while (remaining >= 0x80) {
    out.add((remaining & 0x7f) | 0x80);
    remaining >>= 7;
  }
  out.add(remaining);
  return out;
}

StrapAdvertisedTypes _advertised(List<int> types) {
  final reply = Uint8List.fromList([
    0x10,
    0x00,
    0x01,
    0x02,
    0x00,
    types.length & 0xff,
    types.length >> 8,
    for (final type in types) ...[type, 0x00],
  ]);
  return StrapAdvertisedTypes.fromReply(reply)!;
}

/// A feature blob with only group 2 present and every bit set, except bit 65
/// when [bit65] is false.
StrapFeatureBits _group2Bits({bool bit65 = true}) {
  final block = Uint8List(9)..fillRange(0, 9, 0xff);
  if (!bit65) block[8] &= 0xfd;
  return StrapFeatureBits.fromBlob(
    Uint8List.fromList([0x01, 0x02, block.length, ...block]),
  )!;
}

void main() {
  final anchor = DateTime.utc(2026, 1, 1);
  final plan = SyncWindowPlan(
    perTypeSince: {for (final code in productionFetchTypeCodes) code: anchor},
    logLines: const [],
  );

  test('sync requests uploadable streams, not diagnostic dumps', () async {
    final client = FakeBand();
    await fetchSession(client: client, deviceMac: 'AA:BB', plan: plan);
    expect(
      client.requested,
      unorderedEquals([
        0x01,
        0x0D,
        0x13,
        0x25,
        0x26,
        0x2E,
        0x38,
        0x46,
        0x48,
        0x49,
        0x27,
        0x3A,
        0x3B,
        0x3D,
        0x4A,
        0x4C,
        0x4E,
        0x55,
        0x57,
        0x58,
        0x02,
        0x08,
        0x0B,
        0x11,
        0x12,
        0x1E,
        0x2C,
        0x30,
        0x39,
        0x3F,
        0x40,
        0x42,
      ]),
    );
    expect(client.exchanges.map((r) => r.code), [0x05, 0x06, 0x05]);
  });

  test('each stream is fetched from its own cursor', () async {
    final client = FakeBand();
    final cursors = {
      for (final (index, code) in productionFetchTypeCodes.indexed)
        code: DateTime.utc(2026, 2, 3, index),
    };
    await fetchSession(
      client: client,
      deviceMac: 'AA:BB',
      plan: SyncWindowPlan(perTypeSince: cursors, logLines: const []),
    );

    expect(client.requested, hasLength(cursors.length - 2));
    for (final (index, code) in client.requested.indexed) {
      final key = '0x${code.toRadixString(16).padLeft(2, '0').toUpperCase()}';
      // 0x2C always starts at local midnight, not at a cursor.
      if (code == 0x2C) continue;
      expect(client.windows[index], cursors[key], reason: '$key cursor');
    }
    expect(
      client.exchanges.first.since,
      cursors['0x05'],
      reason: 'the pair job starts at the earlier of the two cursors',
    );
  });

  test('payload carries the session, catalog and raw bytes', () async {
    final payload = await fetchSession(
      client: FakeBand(bytes: const [2, 0, 1, 2]),
      deviceMac: 'AA:BB',
      plan: plan,
    );

    expect(payload.session.sessionId, isNotEmpty);
    expect(payload.session.endedAt, isNotNull);
    expect(payload.session.deviceMac, 'AA:BB');
    expect(payload.session.batteryPercent, 87);
    expect(payload.rawByCode.keys, productionFetchTypeCodes);
    expect(
      payload.catalog.chunked.map((entry) => entry.code),
      productionFetchTypeCodes,
    );
    expect(
      payload.catalog.chunked.every((entry) => entry.status == DumpStatus.ok),
      isTrue,
    );
  });

  test('a kind trace carries its START, range, bytes and elapsed', () async {
    final lines = <String>[];
    final trace = SyncTrace(
      run: 9,
      trigger: 'manual',
      log: lines.add,
      now: () => anchor,
    )..start(phase: 'fetching', lease: 'sync');
    var now = anchor;
    final client = FakeBand(
      bytes: const [1, 2, 3, 4],
      onFetch: (code) {
        if (code == 0x01) now = now.add(const Duration(minutes: 5));
      },
    );

    await fetchSession(
      client: client,
      deviceMac: null,
      plan: plan,
      trace: trace,
      now: () => now,
    );

    final heart = lines.firstWhere((line) => line.contains('kind=0x01'));
    expect(heart, contains('from=${anchor.toIso8601String()}'));
    expect(heart, contains('to=${anchor.toIso8601String()}'));
    expect(heart, contains('bytes=4'));
    expect(heart, contains('outcome=complete'));
    expect(
      heart,
      contains('elapsed_ms=300000'),
      reason: 'elapsed is measured separately from the request window',
    );
    expect(
      lines.every((line) => line.startsWith('sync run=9 phase=fetching')),
      isTrue,
    );
  });

  test('a timed-out kind traces zero bytes and its category', () async {
    final lines = <String>[];
    final trace = SyncTrace(run: 9, trigger: 'manual', log: lines.add)
      ..start(phase: 'fetching');

    await fetchSession(
      client: FakeBand(outcome: TypeFetchOutcome.timedOut),
      deviceMac: null,
      plan: plan,
      trace: trace,
    );

    final heart = lines.firstWhere((line) => line.contains('kind=0x01'));
    expect(heart, contains('bytes=0'));
    expect(heart, contains('outcome=timed_out'));
    expect(heart, contains('elapsed_ms='));
  });

  test('a timed-out type never exposes partial bytes for upload', () async {
    final payload = await fetchSession(
      client: FakeBand(
        bytes: const [1, 2, 3],
        outcome: TypeFetchOutcome.timedOut,
      ),
      deviceMac: null,
      plan: plan,
    );

    expect(payload.rawByCode, isEmpty);
    expect(
      payload.catalog.chunked.every(
        (entry) =>
            entry.status == DumpStatus.unknown &&
            entry.bytes == 0 &&
            entry.file == null,
      ),
      isTrue,
    );
  });

  test('catalog entries keep the strap round segments', () async {
    final payload = await fetchSession(
      client: FakeBand(
        bytes: const [1, 2, 3],
        segments: [
          SyncPageAnchor(byteOffset: 66, roundStart: DateTime.utc(2026, 1, 1)),
        ],
      ),
      deviceMac: null,
      plan: plan,
    );

    expect(
      payload.catalog.chunked.first.roundSegments.map((s) => s.byteOffset),
      [66],
    );
  });

  test('the payload carries the probe entries in receipt order', () async {
    final entries = [
      ProbeEntry(
        kind: 'feature_blob',
        receivedAt: DateTime.utc(2026, 12, 13, 8),
        bytes: Uint8List.fromList([2, 1, 1, 1, 0xff]),
      ),
      ProbeEntry(
        kind: 'history_version',
        receivedAt: DateTime.utc(2026, 12, 13, 8, 0, 1),
        bytes: Uint8List(0),
      ),
    ];
    final payload = await fetchSession(
      client: FakeBand(bytes: const [1, 2, 3], probeEntries: entries),
      deviceMac: null,
      plan: plan,
    );

    expect(payload.probe.map((e) => e.kind), [
      'feature_blob',
      'history_version',
    ]);
    expect(payload.probe.last.bytes, isEmpty);
  });

  test('catalog json carries every page fact of an anchor', () async {
    final headerTime = DateTime.utc(2026, 12, 13, 2, 30, 15);
    final payload = await fetchSession(
      client: FakeBand(
        bytes: const [1, 2, 3],
        segments: [
          SyncPageAnchor(
            byteOffset: 66,
            roundStart: headerTime,
            status: 1,
            size: 66,
            headerTime: headerTime,
            tzQuarterHours: -4,
            expansionHex: '01ab',
            compressed: true,
            wireSize: 20,
          ),
        ],
      ),
      deviceMac: null,
      plan: plan,
    );

    final segment =
        (payload.catalog.chunked.first.toJson()['roundSegments'] as List)
            .single;
    expect(segment, {
      'byteOffset': 66,
      'roundStart': '2026-12-13T08:00:15',
      'status': 1,
      'size': 66,
      'headerTime': '2026-12-13T02:30:15.000Z',
      'tzQuarterHours': -4,
      'expansionHex': '01ab',
      'compressed': true,
      'wireSize': 20,
    });
  });

  test('a strap that drops mid-fetch aborts the fetch', () async {
    await expectLater(
      fetchSession(
        client: FakeBand(outcome: TypeFetchOutcome.disconnected),
        deviceMac: null,
        plan: plan,
      ),
      throwsA(isA<BandLinkDisconnectedException>()),
    );
  });

  test('a drop mid-fetch hands what was read, the cut type included, to '
      'onInterrupted before it throws', () async {
    SyncPayload? partial;
    await expectLater(
      fetchSession(
        client: FakeBand(
          bytesByCode: {
            0x01: [1, 2, 3, 4],
            0x49: [9, 9],
          },
          outcomeByCode: {0x49: TypeFetchOutcome.disconnected},
        ),
        deviceMac: null,
        plan: plan,
        onInterrupted: (payload) => partial = payload,
      ),
      throwsA(isA<BandLinkDisconnectedException>()),
    );

    expect(partial!.rawByCode['0x01'], [1, 2, 3, 4]);
    expect(partial!.rawByCode['0x49'], [9, 9]);
    expect(partial!.incompleteTypes['0x49'], TypeFetchOutcome.disconnected);
    expect(partial!.incompleteTypes.containsKey('0x01'), isFalse);
  });

  group('workout pairs', () {
    final pairStart = DateTime.utc(2026, 1, 2);

    test('a summary and its detail share one cursor and one job', () async {
      final cursors =
          {for (final code in productionFetchTypeCodes) code: anchor}
            ..['0x05'] = pairStart
            ..['0x06'] = DateTime.utc(2026, 1, 3);
      final client = FakeBand(
        workoutSteps: [
          (
            raw: _summaryBlob(pairStart.add(const Duration(minutes: 1))),
            expected: 1,
            outcome: TypeFetchOutcome.complete,
            roundStart: pairStart,
            roundSegments: const <SyncPageAnchor>[],
          ),
          (
            raw: _detailPage(pairStart),
            expected: 1,
            outcome: TypeFetchOutcome.complete,
            roundStart: pairStart,
            roundSegments: const <SyncPageAnchor>[],
          ),
          (
            raw: Uint8List(0),
            expected: 0,
            outcome: TypeFetchOutcome.complete,
            roundStart: null,
            roundSegments: const <SyncPageAnchor>[],
          ),
        ],
      );

      final payload = await fetchSession(
        client: client,
        deviceMac: null,
        plan: SyncWindowPlan(perTypeSince: cursors, logLines: const []),
      );

      expect(
        client.exchanges.map((r) => (r.code, r.since)),
        [
          (0x05, pairStart),
          (0x06, pairStart),
          (0x05, pairStart.add(const Duration(seconds: 1))),
        ],
        reason:
            'the pair shares a cursor and the next START is the '
            'summary header plus one second',
      );
      final summary = payload.catalog.chunked.firstWhere(
        (entry) => entry.code == '0x05',
      );
      final detail = payload.catalog.chunked.firstWhere(
        (entry) => entry.code == '0x06',
      );
      expect(summary.status, DumpStatus.ok);
      expect(detail.status, DumpStatus.ok);
      expect(summary.roundStart, pairStart);
      expect(detail.roundStart, pairStart);
      expect(summary.roundSegments.single.byteOffset, 0);
      expect(detail.roundSegments.single.byteOffset, 0);
      expect(payload.rawByCode['0x05'], isNotEmpty);
      expect(payload.rawByCode['0x06'], isNotEmpty);
      expect(payload.incompleteTypes, isEmpty);
    });

    test('the trace counts detail pages that match no summary', () async {
      final track = pairStart.add(const Duration(minutes: 1));
      Future<String> detailLine(Uint8List detailRaw, DateTime stamp) async {
        final lines = <String>[];
        final trace = SyncTrace(run: 4, trigger: 'manual', log: lines.add)
          ..start(phase: 'fetching');
        final cursors =
            {for (final code in productionFetchTypeCodes) code: anchor}
              ..['0x05'] = pairStart
              ..['0x06'] = pairStart;
        await fetchSession(
          client: FakeBand(
            workoutSteps: [
              (
                raw: _summaryBlob(track),
                expected: 1,
                outcome: TypeFetchOutcome.complete,
                roundStart: pairStart,
                roundSegments: const <SyncPageAnchor>[],
              ),
              (
                raw: detailRaw,
                expected: 1,
                outcome: TypeFetchOutcome.complete,
                roundStart: stamp,
                roundSegments: const <SyncPageAnchor>[],
              ),
              (
                raw: Uint8List(0),
                expected: 0,
                outcome: TypeFetchOutcome.complete,
                roundStart: null,
                roundSegments: const <SyncPageAnchor>[],
              ),
            ],
          ),
          deviceMac: null,
          plan: SyncWindowPlan(perTypeSince: cursors, logLines: const []),
          trace: trace,
        );
        return lines.firstWhere((line) => line.contains('kind=0x06'));
      }

      expect(
        await detailLine(_detailPage(track), track),
        contains('unmatched=0'),
      );
      expect(
        await detailLine(_detailPage(track), pairStart),
        contains('unmatched=1'),
        reason: 'the page is stamped with a start no summary owns',
      );
    });

    test('a failed detail exchange stores neither workout type', () async {
      final client = FakeBand(
        bytes: const [1, 2, 3, 4],
        workoutSteps: [
          (
            raw: _summaryBlob(pairStart.add(const Duration(minutes: 1))),
            expected: 1,
            outcome: TypeFetchOutcome.complete,
            roundStart: pairStart,
            roundSegments: const <SyncPageAnchor>[],
          ),
          (
            raw: Uint8List(0),
            expected: -1,
            outcome: TypeFetchOutcome.refused,
            roundStart: null,
            roundSegments: const <SyncPageAnchor>[],
          ),
        ],
      );

      final payload = await fetchSession(
        client: client,
        deviceMac: null,
        plan: plan,
      );

      expect(payload.rawByCode.containsKey('0x05'), isFalse);
      expect(payload.rawByCode.containsKey('0x06'), isFalse);
      final summary = payload.catalog.chunked.firstWhere(
        (entry) => entry.code == '0x05',
      );
      final detail = payload.catalog.chunked.firstWhere(
        (entry) => entry.code == '0x06',
      );
      expect(summary.status, DumpStatus.unknown);
      expect(detail.status, DumpStatus.rejected);
      expect(payload.incompleteTypes['0x05'], TypeFetchOutcome.refused);
      expect(payload.incompleteTypes['0x06'], TypeFetchOutcome.refused);
      expect(
        payload.rawByCode['0x01'],
        isNotEmpty,
        reason: 'the other types still upload',
      );
    });

    test('an unreadable summary leaves both types incomplete', () async {
      final next = pairStart.add(const Duration(minutes: 1));
      final summaryBytes = _summaryBlob(
        pairStart.add(const Duration(minutes: 1)),
      );
      final client = FakeBand(
        workoutSteps: [
          (
            raw: Uint8List.fromList([1, 2, 3]),
            expected: 1,
            outcome: TypeFetchOutcome.complete,
            roundStart: pairStart,
            roundSegments: const <SyncPageAnchor>[],
          ),
          (
            raw: summaryBytes,
            expected: 1,
            outcome: TypeFetchOutcome.complete,
            roundStart: next,
            roundSegments: const <SyncPageAnchor>[],
          ),
          (
            raw: _detailPage(next),
            expected: 1,
            outcome: TypeFetchOutcome.complete,
            roundStart: next,
            roundSegments: const <SyncPageAnchor>[],
          ),
          (
            raw: Uint8List(0),
            expected: 0,
            outcome: TypeFetchOutcome.complete,
            roundStart: null,
            roundSegments: const <SyncPageAnchor>[],
          ),
        ],
      );

      final payload = await fetchSession(
        client: client,
        deviceMac: null,
        plan: plan,
      );

      final summary = payload.catalog.chunked.firstWhere(
        (entry) => entry.code == '0x05',
      );
      expect(summary.status, DumpStatus.ok);
      expect(summary.bytes, summaryBytes.length);
      expect(summary.roundSegments.single.roundStart, next);
      expect(payload.rawByCode['0x05'], summaryBytes);
      expect(payload.incompleteTypes['0x05'], TypeFetchOutcome.badPage);
      expect(payload.incompleteTypes['0x06'], TypeFetchOutcome.badPage);
    });
  });

  group('incomplete types', () {
    test('a clean run lists no incomplete types', () async {
      final payload = await fetchSession(
        client: FakeBand(bytes: const [1, 2, 3, 4]),
        deviceMac: null,
        plan: plan,
      );
      expect(payload.incompleteTypes, isEmpty);
    });

    test('a stopped type uploads its accepted pages and is listed', () async {
      final payload = await fetchSession(
        client: FakeBand(
          bytes: const [1, 2, 3, 4],
          bytesByCode: {
            0x01: [1, 2, 3, 4, 5, 6, 7, 8],
          },
          outcomeByCode: {0x01: TypeFetchOutcome.badPage},
          segments: [
            SyncPageAnchor(byteOffset: 0, roundStart: DateTime.utc(2026)),
            SyncPageAnchor(byteOffset: 4, roundStart: DateTime.utc(2026, 1, 2)),
          ],
        ),
        deviceMac: null,
        plan: plan,
      );
      final entry = payload.catalog.chunked.firstWhere((e) => e.code == '0x01');
      expect(entry.status, DumpStatus.ok);
      expect(entry.bytes, 8);
      expect(entry.roundSegments.map((s) => s.byteOffset), [0, 4]);
      expect(payload.rawByCode['0x01'], [1, 2, 3, 4, 5, 6, 7, 8]);
      expect(payload.incompleteTypes, {'0x01': TypeFetchOutcome.badPage});
      expect(payload.rawByCode, hasLength(productionFetchTypeCodes.length));
    });

    test('a stopped type with no accepted page is unknown', () async {
      final payload = await fetchSession(
        client: FakeBand(
          bytes: const [1, 2, 3, 4],
          bytesByCode: {0x13: const []},
          outcomeByCode: {0x13: TypeFetchOutcome.badPage},
        ),
        deviceMac: null,
        plan: plan,
      );
      final entry = payload.catalog.chunked.firstWhere((e) => e.code == '0x13');
      expect(entry.status, DumpStatus.unknown);
      expect(entry.bytes, 0);
      expect(payload.rawByCode.containsKey('0x13'), isFalse);
      expect(payload.incompleteTypes, {'0x13': TypeFetchOutcome.badPage});
    });

    test('a refused START is rejected and listed', () async {
      final payload = await fetchSession(
        client: FakeBand(
          bytes: const [1, 2, 3, 4],
          bytesByCode: {0x25: const []},
          expectedByCode: {0x25: -1},
          outcomeByCode: {0x25: TypeFetchOutcome.refused},
        ),
        deviceMac: null,
        plan: plan,
      );
      final entry = payload.catalog.chunked.firstWhere((e) => e.code == '0x25');
      expect(entry.status, DumpStatus.rejected);
      expect(payload.incompleteTypes, {'0x25': TypeFetchOutcome.refused});
    });

    test('a malformed START with a known count is still rejected', () async {
      final payload = await fetchSession(
        client: FakeBand(
          bytes: const [1, 2, 3, 4],
          bytesByCode: {0x2E: const []},
          expectedByCode: {0x2E: 5},
          outcomeByCode: {0x2E: TypeFetchOutcome.malformed},
        ),
        deviceMac: null,
        plan: plan,
      );
      final entry = payload.catalog.chunked.firstWhere((e) => e.code == '0x2E');
      expect(entry.status, DumpStatus.rejected);
      expect(payload.incompleteTypes, {'0x2E': TypeFetchOutcome.malformed});
    });

    test('a timed-out type uploads nothing and is listed', () async {
      final payload = await fetchSession(
        client: FakeBand(
          bytes: const [1, 2, 3, 4],
          bytesByCode: {
            0x13: const [9, 9, 9, 9],
          },
          outcomeByCode: {0x13: TypeFetchOutcome.timedOut},
        ),
        deviceMac: null,
        plan: plan,
      );
      expect(payload.rawByCode.containsKey('0x13'), isFalse);
      expect(payload.incompleteTypes, {'0x13': TypeFetchOutcome.timedOut});
    });

    test('the 30-minute limit stops the remaining types', () async {
      var clock = DateTime.utc(2026, 1, 1);
      final client = FakeBand(
        bytes: const [1, 2, 3, 4],
        onFetch: (code) {
          if (code == 0x01) clock = clock.add(const Duration(minutes: 31));
        },
      );
      final payload = await fetchSession(
        client: client,
        deviceMac: null,
        plan: plan,
        now: () => clock,
      );

      expect(client.requested, [0x3A, 0x42, 0x48, 0x01]);
      expect(client.exchanges, isEmpty);
      expect(payload.catalog.chunked, hasLength(productionRecordTypes.length));
      final skipped = productionRecordTypes.skip(4).map((type) => type.key);
      expect(payload.incompleteTypes.keys, unorderedEquals(skipped));
      expect(
        payload.incompleteTypes.values.every(
          (outcome) => outcome == TypeFetchOutcome.timedOut,
        ),
        isTrue,
      );
      expect(
        payload.catalog.chunked
            .skip(4)
            .every((entry) => entry.status == DumpStatus.unknown),
        isTrue,
      );
      expect(payload.rawByCode.keys, ['0x3A', '0x42', '0x48', '0x01']);
    });

    test('with no overall limit every type is read past 30 minutes', () async {
      var clock = DateTime.utc(2026, 1, 1);
      final client = FakeBand(
        bytes: const [1, 2, 3, 4],
        onFetch: (_) => clock = clock.add(const Duration(minutes: 31)),
      );
      final payload = await fetchSession(
        client: client,
        deviceMac: null,
        plan: plan,
        now: () => clock,
        timeLimit: null,
      );

      expect(payload.incompleteTypes, isEmpty);
      expect(
        payload.catalog.chunked.map((entry) => entry.code),
        productionRecordTypes.map((type) => type.key),
      );
      expect(client.requested.length, greaterThan(3));
    });

    test('a fast-charging strap stops the fetch', () async {
      final client = FakeBand(
        bytes: const [1, 2, 3, 4],
        workoutSteps: [
          (
            raw: Uint8List(0),
            expected: 0,
            outcome: TypeFetchOutcome.fastCharge,
            roundStart: null,
            roundSegments: const <SyncPageAnchor>[],
          ),
        ],
      );
      final payload = await fetchSession(
        client: client,
        deviceMac: null,
        plan: plan,
      );

      expect(client.requested, [0x3A, 0x42, 0x48, 0x01]);
      expect(client.exchanges.single.code, 0x05);
      final entries = payload.catalog.chunked;
      expect(entries, hasLength(productionRecordTypes.length));

      final first = entries.firstWhere((e) => e.code == '0x01');
      expect(first.status, DumpStatus.ok);
      expect(payload.rawByCode['0x01'], [1, 2, 3, 4]);
      expect(payload.rawByCode.keys, ['0x3A', '0x42', '0x48', '0x01']);

      final remaining = productionRecordTypes.skip(4).map((type) => type.key);
      for (final key in remaining) {
        final entry = entries.firstWhere((e) => e.code == key);
        expect(entry.status, DumpStatus.unknown);
        expect(entry.bytes, 0);
      }
      expect(payload.incompleteTypes.keys, unorderedEquals(remaining));
      expect(
        payload.incompleteTypes.values.every(
          (outcome) => outcome == TypeFetchOutcome.fastCharge,
        ),
        isTrue,
      );
    });
  });

  group('capability gates', () {
    test(
      'a sync does not request dump-only or unknown advertised codes',
      () async {
        final client = FakeBand(advertised: _advertised([0x01, 0x07, 0x5A]));

        await fetchSession(client: client, deviceMac: null, plan: plan);

        expect(client.requested, [0x01]);
      },
    );

    test('0x58 runs when advertised and is skipped when not', () async {
      final offered = FakeBand(advertised: _advertised([0x01, 0x58]));
      await fetchSession(client: offered, deviceMac: null, plan: plan);
      expect(offered.requested, [0x01, 0x58]);

      final absent = FakeBand(advertised: _advertised([0x01]));
      await fetchSession(client: absent, deviceMac: null, plan: plan);
      expect(absent.requested, [0x01]);
    });

    test('0x58 is requested when the advertised query fails', () async {
      final client = FakeBand();

      await fetchSession(client: client, deviceMac: null, plan: plan);

      expect(client.requested, contains(0x58));
      expect(client.requested, isNot(contains(0x07)));
    });

    test('a 0x58 page uploads raw under its START header time', () async {
      final anchor = DateTime.utc(2026, 12, 12, 6);
      final raw = List<int>.generate(36, (i) => i + 1);
      final payload = await fetchSession(
        client: FakeBand(
          bytesByCode: {0x58: raw},
          segments: [SyncPageAnchor(byteOffset: 0, roundStart: anchor)],
        ),
        deviceMac: null,
        plan: plan,
      );

      expect(payload.rawByCode['0x58'], raw);
      final entry = payload.catalog.chunked.firstWhere((e) => e.code == '0x58');
      expect(entry.file, '0x58_raw.bin');
      expect(entry.roundSegments.single.byteOffset, 0);
      expect(entry.roundSegments.single.roundStart, anchor);
      // The next START is header + 3 x 60 s + 1 s.
      expect(entry.cursor, anchor.add(const Duration(minutes: 2, seconds: 61)));
    });

    test('a type the strap does not advertise is not requested', () async {
      final client = FakeBand(advertised: _advertised([0x01]));

      final payload = await fetchSession(
        client: client,
        deviceMac: null,
        plan: plan,
      );

      expect(client.advertisedReads, 1);
      expect(client.requested, [0x01]);
      expect(client.exchanges, isEmpty, reason: '0x05 is not advertised');
      expect(payload.incompleteTypes, isEmpty);
      expect(
        payload.catalog.chunked
            .where((entry) => entry.code != '0x01')
            .every((entry) => entry.status == DumpStatus.unknown),
        isTrue,
      );
    });

    test('group 2 with bit 65 clear skips 0x48', () async {
      final client = FakeBand(featureBits: _group2Bits(bit65: false));

      final payload = await fetchSession(
        client: client,
        deviceMac: null,
        plan: plan,
      );

      expect(client.requested, contains(0x01));
      expect(client.requested, isNot(contains(0x48)));
      expect(
        payload.catalog.chunked
            .firstWhere((entry) => entry.code == '0x48')
            .status,
        DumpStatus.unknown,
      );
      expect(payload.incompleteTypes, isEmpty);
    });

    test('group 2 with bit 65 set requests 0x48', () async {
      final client = FakeBand(featureBits: _group2Bits());

      await fetchSession(client: client, deviceMac: null, plan: plan);

      expect(client.requested, contains(0x48));
    });

    test(
      'a failed advertised query and unknown bits request every type',
      () async {
        final client = FakeBand(advertised: null, featureBits: null);

        await fetchSession(client: client, deviceMac: null, plan: plan);

        expect(client.advertisedReads, 1);
        expect(
          client.requested,
          unorderedEquals(
            productionRecordTypes
                .map((type) => type.code)
                .where((code) => code != 0x05 && code != 0x06),
          ),
        );
        expect(client.exchanges, isNotEmpty, reason: '0x05 is requested too');
      },
    );
  });

  group('progress', () {
    test('counts every requested type, including a failed one', () async {
      final client = FakeBand(outcome: TypeFetchOutcome.failed);
      final progress = <(int, int)>[];
      final total = productionRecordTypes.length;

      await fetchSession(
        client: client,
        deviceMac: 'AA:BB',
        plan: plan,
        onProgress: (finished, all, {double typeFraction = 0}) =>
            progress.add((finished, all)),
      );

      expect(progress.first, (0, total));
      expect(progress.last, (total, total));
      expect(progress.map((step) => step.$2), everyElement(total));
      for (var i = 1; i < progress.length; i++) {
        expect(progress[i].$1, greaterThanOrEqualTo(progress[i - 1].$1));
      }
    });

    test('a gated-out type lowers the total', () async {
      final client = FakeBand(advertised: _advertised([0x01]));
      final progress = <(int, int)>[];

      await fetchSession(
        client: client,
        deviceMac: null,
        plan: plan,
        onProgress: (finished, total, {double typeFraction = 0}) =>
            progress.add((finished, total)),
      );

      expect(progress.first, (0, 1));
      expect(progress.last, (1, 1));
    });

    test('rounds of one type report how far its window is covered', () async {
      final start = DateTime.utc(2026, 1, 1);
      final now = start.add(const Duration(days: 10));
      final client = FakeBand(
        roundCursors: {
          0x01: [
            start,
            start.add(const Duration(days: 5)),
            start.add(const Duration(days: 2)),
            start.add(const Duration(days: 30)),
          ],
        },
      );
      final steps = <(int, double)>[];

      await fetchSession(
        client: client,
        deviceMac: null,
        plan: SyncWindowPlan(perTypeSince: {'0x01': start}, logLines: const []),
        types: [strapRecordType(0x01)!],
        now: () => now,
        onProgress: (finished, total, {double typeFraction = 0}) =>
            steps.add((finished, (finished + typeFraction) / total)),
      );

      // Start, four rounds (a cursor that goes back never lowers it, one past
      // now stops at the end of the window), then the finished type.
      expect(steps.map((step) => step.$2), [0, 0, 0.5, 0.5, 1, 1]);
      expect(steps.map((step) => step.$1), [0, 0, 0, 0, 0, 1]);
    });

    test('the workout pair reports its cursor across both types', () async {
      final start = DateTime.utc(2026, 1, 1);
      final now = start.add(const Duration(days: 10));
      final client = FakeBand();
      final fractions = <double>[];

      await fetchSession(
        client: client,
        deviceMac: null,
        plan: SyncWindowPlan(
          perTypeSince: {'0x05': start, '0x06': start},
          logLines: const [],
        ),
        types: [strapRecordType(0x05)!, strapRecordType(0x06)!],
        now: () => now,
        onProgress: (finished, total, {double typeFraction = 0}) =>
            fractions.add(typeFraction),
      );

      // Start, the first request at the window start, the second one second
      // later, then the pair finished.
      expect(fractions, hasLength(4));
      expect(fractions[1], 0);
      expect(fractions[2], inExclusiveRange(0, 0.001));
      expect(fractions[3], 0);
    });
  });
}
