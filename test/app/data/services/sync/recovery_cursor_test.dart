import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/services/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/app/data/services/sync/sync_fetcher.dart';
import 'package:heliolytics/app/data/services/sync/sync_payload.dart';
import 'package:heliolytics/app/data/services/sync/sync_window_plan.dart';

import 'sync_fetcher_test.dart' show FakeBand;

List<int> _u32(int v) => [for (var i = 0; i < 4; i++) (v >> (8 * i)) & 0xff];

/// One 0x46 frame: u32 track start, u32 count, then [count] one-second bpm.
List<int> _block(DateTime start, int count) => [
  ..._u32(start.millisecondsSinceEpoch ~/ 1000),
  ..._u32(count),
  for (var i = 0; i < count; i++) 60 + i % 40,
];

/// The one block the strap returned in the phone E2E: track
/// 2026-08-31T02:28:17Z, 180 bpm bytes, 188 bytes in all.
const String _realBlockHex =
    'c1e6946ab40000006b6a6969696a6a6b6b6b6b6b6a69696a6a6b6c6c6e6d6c6c6b6a6969'
    '696a69696969696a6a6a6c6b6b6b6b6b6d6c6c6d6c6a69696867676666666665656566676'
    '767686968686867686868676768686768696a6a6a6a6b6b6c6e6f6d6d6c6b6b6b6a6a6968'
    '6969696a6b6f707071717170717171706f6f6e6d6d6d6c6c6c6c6c6c6c6c6c6c6c6d6c6c6'
    'd6c6c6c6c6c6c6c6c6d6c6b6c6c6b6b6b6b6b6c6c6e6d6d6d6d6c6b6b6b6b6a6967666565'
    '666767676866';

Uint8List _hex(String hex) => Uint8List.fromList([
  for (var i = 0; i < hex.length; i += 2)
    int.parse(hex.substring(i, i + 2), radix: 16),
]);

TypeFetchResult _page(
  List<int> raw, {
  TypeFetchOutcome outcome = TypeFetchOutcome.complete,
}) => (
  raw: Uint8List.fromList(raw),
  expected: raw.isEmpty ? 0 : 1,
  outcome: outcome,
  roundStart: DateTime.utc(2026, 8, 31, 8),
  roundSegments: [
    SyncPageAnchor(byteOffset: 0, roundStart: DateTime.utc(2026, 8, 31, 8)),
  ],
);

void main() {
  final now = DateTime.utc(2026, 12, 19, 9);
  final since = DateTime.utc(2026, 8, 1);
  final type = strapRecordType(0x46)!;
  final segments = [
    SyncPageAnchor(byteOffset: 0, roundStart: DateTime.utc(2026, 8, 31)),
  ];
  const second = Duration(seconds: 1);

  DateTime? cursorOf(List<List<int>> blocks, {DateTime? at}) {
    final raw = Uint8List.fromList([for (final b in blocks) ...b]);
    return nextCursorFor(type, raw, segments, at ?? now);
  }

  Future<SyncPayload> fetch(
    FakeBand band, {
    DateTime Function()? clock,
    Duration? timeLimit,
  }) => fetchSession(
    client: band,
    deviceMac: null,
    plan: SyncWindowPlan(perTypeSince: {'0x46': since}, logLines: const []),
    types: [type],
    now: clock ?? () => now,
    timeLimit: timeLimit ?? const Duration(minutes: 5),
  );

  test('the latest block start plus one second, blocks out of order', () {
    final first = DateTime.utc(2026, 8, 31, 2, 28, 17);
    final latest = DateTime.utc(2026, 12, 8, 15, 28, 54);
    final middle = DateTime.utc(2026, 10, 2, 6, 1, 9);
    expect(
      cursorOf([_block(first, 300), _block(latest, 1200), _block(middle, 45)]),
      latest.add(second),
    );
    expect(
      cursorOf([_block(latest, 1200), _block(first, 300), _block(middle, 45)]),
      latest.add(second),
    );
  });

  test('a latest block at now is capped at now', () {
    expect(cursorOf([_block(now, 10)]), now);
    expect(
      cursorOf([_block(DateTime.utc(2026, 12, 19, 8), 10)]),
      DateTime.utc(2026, 12, 19, 8, 0, 1),
    );
  });

  test('the real E2E block counts 180 samples and marks start + 1 s', () async {
    final raw = _hex(_realBlockHex);
    expect(raw, hasLength(188));
    final payload = await fetch(
      FakeBand(
        scripted: {
          0x46: [_page(raw)],
        },
      ),
    );

    final entry = payload.catalog.chunked.single;
    expect(entry.samples, 180, reason: 'bpm bytes, not 188 ~/ 4');
    expect(entry.bytes, 188);
    expect(entry.cursor, DateTime.utc(2026, 8, 31, 2, 28, 18));
  });

  group('draining blocks in one run', () {
    final a = DateTime.utc(2026, 8, 31, 2, 28, 17);
    final b = DateTime.utc(2026, 9, 3, 6, 10, 0);
    final c = DateTime.utc(2026, 9, 9, 18, 45, 30);

    test('three blocks, one per exchange, make one upload', () async {
      final blocks = [_block(a, 180), _block(b, 60), _block(c, 90)];
      final band = FakeBand(
        scripted: {
          0x46: [for (final block in blocks) _page(block)],
        },
      );

      final payload = await fetch(band);

      expect(
        band.windows,
        [since, a.add(second), b.add(second), c.add(second)],
        reason: 'each request starts one second after the latest block',
      );
      expect(payload.rawByCode['0x46'], [for (final x in blocks) ...x]);
      final entry = payload.catalog.chunked.single;
      expect(entry.cursor, c.add(second));
      expect(entry.samples, 330);
      expect(
        entry.roundSegments.map((s) => s.byteOffset),
        [0, 188, 188 + 68],
        reason: 'each block keeps its own anchor for an upload split',
      );
      expect(payload.incompleteTypes, isEmpty);
    });

    test('a repeated block stops the run and is stored once', () async {
      final band = FakeBand(
        scripted: {
          0x46: [_page(_block(a, 180)), _page(_block(a, 180))],
        },
      );

      final payload = await fetch(band);

      expect(band.windows, [since, a.add(second)]);
      expect(payload.rawByCode['0x46'], _block(a, 180));
      expect(payload.catalog.chunked.single.cursor, a.add(second));
      expect(payload.incompleteTypes, isEmpty);
    });

    test('a block at now stops without asking past it', () async {
      final band = FakeBand(
        scripted: {
          0x46: [_page(_block(now, 10)), _page(_block(now, 10))],
        },
      );

      final payload = await fetch(band);

      expect(band.windows, [since]);
      expect(payload.catalog.chunked.single.cursor, now);
    });

    test('the sync deadline stops it timed out, with no mark', () async {
      var clock = now;
      final band = FakeBand(
        scripted: {
          0x46: [_page(_block(a, 180)), _page(_block(b, 60))],
        },
        onFetch: (_) => clock = clock.add(const Duration(minutes: 2)),
      );

      final payload = await fetch(
        band,
        clock: () => clock,
        timeLimit: const Duration(minutes: 3),
      );

      expect(band.windows, [since, a.add(second)]);
      expect(payload.incompleteTypes['0x46'], TypeFetchOutcome.timedOut);
      expect(
        payload.rawByCode.containsKey('0x46'),
        isFalse,
        reason: 'a timed-out type is dropped whole and read again next sync',
      );
      expect(payload.catalog.chunked.single.cursor, isNull);
    });

    test(
      'a failed later exchange keeps the blocks and sends no mark',
      () async {
        final band = FakeBand(
          scripted: {
            0x46: [
              _page(_block(a, 180)),
              _page(const [], outcome: TypeFetchOutcome.badPage),
            ],
          },
        );

        final payload = await fetch(band);

        expect(payload.rawByCode['0x46'], _block(a, 180));
        expect(payload.incompleteTypes['0x46'], TypeFetchOutcome.badPage);
        expect(payload.catalog.chunked.single.cursor, isNull);
      },
    );
  });
}
