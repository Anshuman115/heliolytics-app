import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/strap/fetch/record_types.dart';
import 'package:heliolytics/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/strap/fetch/band_link_port.dart';
import 'package:heliolytics/sync/dump_status.dart';
import 'package:heliolytics/sync/sync_fetcher.dart';
import 'package:heliolytics/sync/sync_window_plan.dart';

class FakeBand implements BandLinkPort {
  FakeBand({
    this.bytes = const [],
    this.outcome = TypeFetchOutcome.complete,
    this.segments = const [],
  });

  final List<int> bytes;
  final TypeFetchOutcome outcome;
  final List<SyncPageAnchor> segments;
  final requested = <int>[];
  final windows = <DateTime>[];

  @override
  Future<TypeFetchResult> fetchCode(int code, DateTime since) async {
    requested.add(code);
    windows.add(since);
    return (
      raw: Uint8List.fromList(bytes),
      expected: 0,
      outcome: outcome,
      roundStart: null,
      roundSegments: segments,
    );
  }

  @override
  int? get batteryPercent => 87;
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
    expect(client.requested, unorderedEquals([
      0x01, 0x05, 0x06, 0x0D, 0x13, 0x25,
      0x26, 0x2E, 0x38, 0x46, 0x48, 0x49,
    ]));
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

    expect(client.requested, hasLength(cursors.length));
    for (final (index, code) in client.requested.indexed) {
      final key = '0x${code.toRadixString(16).padLeft(2, '0').toUpperCase()}';
      expect(client.windows[index], cursors[key], reason: '$key cursor');
    }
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
}
