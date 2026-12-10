import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/services/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/sync/dump_status.dart';
import 'package:heliolytics/app/data/services/sync/sync_fetcher.dart';
import 'package:heliolytics/app/data/services/sync/sync_window_plan.dart';

class FakeBand implements BandLinkPort {
  FakeBand({
    this.bytes = const [],
    this.outcome = TypeFetchOutcome.complete,
    this.segments = const [],
    this.outcomeByCode = const {},
    this.bytesByCode = const {},
    this.expectedByCode = const {},
  });

  final Map<int, TypeFetchOutcome> outcomeByCode;
  final Map<int, List<int>> bytesByCode;
  final Map<int, int> expectedByCode;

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
      raw: Uint8List.fromList(bytesByCode[code] ?? bytes),
      expected: expectedByCode[code] ?? 0,
      outcome: outcomeByCode[code] ?? outcome,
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
          outcomeByCode: {0x01: TypeFetchOutcome.pageBudget},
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
      expect(payload.incompleteTypes, {'0x01': TypeFetchOutcome.pageBudget});
      expect(payload.rawByCode, hasLength(productionFetchTypeCodes.length));
    });

    test('a stopped type with no accepted page is unknown', () async {
      final payload = await fetchSession(
        client: FakeBand(
          bytes: const [1, 2, 3, 4],
          bytesByCode: {0x05: const []},
          outcomeByCode: {0x05: TypeFetchOutcome.badPage},
        ),
        deviceMac: null,
        plan: plan,
      );
      final entry = payload.catalog.chunked.firstWhere((e) => e.code == '0x05');
      expect(entry.status, DumpStatus.unknown);
      expect(entry.bytes, 0);
      expect(payload.rawByCode.containsKey('0x05'), isFalse);
      expect(payload.incompleteTypes, {'0x05': TypeFetchOutcome.badPage});
    });

    test('a refused START is rejected and listed', () async {
      final payload = await fetchSession(
        client: FakeBand(
          bytes: const [1, 2, 3, 4],
          bytesByCode: {0x06: const []},
          expectedByCode: {0x06: -1},
          outcomeByCode: {0x06: TypeFetchOutcome.refused},
        ),
        deviceMac: null,
        plan: plan,
      );
      final entry = payload.catalog.chunked.firstWhere((e) => e.code == '0x06');
      expect(entry.status, DumpStatus.rejected);
      expect(payload.incompleteTypes, {'0x06': TypeFetchOutcome.refused});
    });

    test('a malformed START with a known count is still rejected', () async {
      final payload = await fetchSession(
        client: FakeBand(
          bytes: const [1, 2, 3, 4],
          bytesByCode: {0x06: const []},
          expectedByCode: {0x06: 5},
          outcomeByCode: {0x06: TypeFetchOutcome.malformed},
        ),
        deviceMac: null,
        plan: plan,
      );
      final entry = payload.catalog.chunked.firstWhere((e) => e.code == '0x06');
      expect(entry.status, DumpStatus.rejected);
      expect(payload.incompleteTypes, {'0x06': TypeFetchOutcome.malformed});
    });

    test('a timed-out type uploads nothing and is listed', () async {
      final payload = await fetchSession(
        client: FakeBand(
          bytes: const [1, 2, 3, 4],
          bytesByCode: {0x13: const [9, 9, 9, 9]},
          outcomeByCode: {0x13: TypeFetchOutcome.timedOut},
        ),
        deviceMac: null,
        plan: plan,
      );
      expect(payload.rawByCode.containsKey('0x13'), isFalse);
      expect(payload.incompleteTypes, {'0x13': TypeFetchOutcome.timedOut});
    });

    test('a fast-charging strap stops the fetch', () async {
      final client = FakeBand(
        bytes: const [1, 2, 3, 4],
        bytesByCode: {0x05: const []},
        outcomeByCode: {0x05: TypeFetchOutcome.fastCharge},
      );
      final payload = await fetchSession(
        client: client,
        deviceMac: null,
        plan: plan,
      );

      expect(client.requested, [0x01, 0x05]);
      final entries = payload.catalog.chunked;
      expect(entries, hasLength(productionRecordTypes.length));

      final first = entries.firstWhere((e) => e.code == '0x01');
      expect(first.status, DumpStatus.ok);
      expect(payload.rawByCode['0x01'], [1, 2, 3, 4]);
      expect(payload.rawByCode.keys, ['0x01']);

      final remaining = productionRecordTypes.skip(1).map((type) => type.key);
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
}
