import 'dart:io' show ZLibEncoder;
import 'dart:typed_data';

import 'package:archive/archive.dart' show getCrc32;
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/strap/fetch/type_sync_engine.dart';

const _tz = 22;
const _window = Duration(milliseconds: 300);
final _ackReply = Uint8List.fromList([0x10, 0x03, 0x01]);

/// A completion reply `10 02 01` carrying the CRC32 LE of [wire].
Uint8List _completion(List<int> wire) {
  final crc = getCrc32(wire);
  return Uint8List.fromList([
    0x10,
    0x02,
    0x01,
    crc & 0xff,
    (crc >> 8) & 0xff,
    (crc >> 16) & 0xff,
    (crc >> 24) & 0xff,
  ]);
}

Uint8List _start(
  int size,
  DateTime start, {
  List<int> expansion = const [],
  int status = 0x01,
}) {
  final wall = start.add(const Duration(minutes: _tz * 15));
  return Uint8List.fromList([
    0x10,
    0x01,
    status,
    size & 0xff,
    (size >> 8) & 0xff,
    0,
    0,
    wall.year & 0xff,
    wall.year >> 8,
    wall.month,
    wall.day,
    wall.hour,
    wall.minute,
    wall.second,
    _tz,
    ...expansion,
  ]);
}

List<int> _u32(DateTime t) {
  final s = t.millisecondsSinceEpoch ~/ 1000;
  return [for (var i = 0; i < 4; i++) (s >> (8 * i)) & 0xff];
}

/// One 0x57 block: start time, count, then [bpm] one byte per second.
List<int> _block(DateTime start, List<int> bpm) => [
  ..._u32(start),
  bpm.length & 0xff,
  bpm.length >> 8,
  ...bpm,
];

/// 5-byte 0x4C / 0x55 record: ts u32, bpm.
List<int> _rec(DateTime t, int bpm) => [..._u32(t), bpm];

class _Run {
  _Run(this.async, int code, DateTime since) {
    engine = TypeSyncEngine((_) async {}, log: logs.add);
    final future = engine.fetchType(
      code,
      since,
      timeout: const Duration(hours: 1),
    );
    future.then((r) => result = r);
  }

  final FakeAsync async;
  late final TypeSyncEngine engine;
  final logs = <String>[];
  TypeFetchResult? result;

  void page(
    DateTime header,
    List<int> bytes, {
    List<int>? wire,
    List<int> expansion = const [],
  }) {
    final accepted = wire ?? bytes;
    engine.onControl(_start(bytes.length, header, expansion: expansion));
    engine.onData(Uint8List.fromList([0, ...accepted]));
    engine.onControl(_completion(accepted));
    async.elapse(_window);
    engine.onControl(_ackReply);
  }

  void empty(DateTime header) {
    engine.onControl(_start(0, header));
    async.flushMicrotasks();
  }

  List<String> get rounds =>
      logs.where((l) => l.startsWith('  request round')).toList();
}

void main() {
  final since = DateTime.utc(2026, 6, 30, 6, 30);
  DateTime at(int s) => since.add(Duration(seconds: s));

  group('0x57 per-second blocks', () {
    test('pages block by block; each next START is the last sample + 1 s', () {
      fakeAsync((async) {
        final run = _Run(async, 0x57, since);
        final first = [
          ..._block(at(0), [60, 61, 62]),
          ..._block(at(10), [70, 71]),
        ];
        final second = _block(at(100), [80]);

        run.page(since, first);
        run.page(at(100), second);
        run.empty(at(101));

        final result = run.result!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, [...first, ...second]);
        expect(run.rounds, [
          '  request round 1: 0x57 from ${since.toIso8601String()}',
          '  request round 2: 0x57 from ${at(12).toIso8601String()}',
          '  request round 3: 0x57 from ${at(101).toIso8601String()}',
        ]);
        expect(result.roundSegments.map((a) => a.byteOffset), [
          0,
          first.length,
        ]);
      });
    });

    test('trailing 0xFF padding is uploaded but not a sample', () {
      fakeAsync((async) {
        final run = _Run(async, 0x57, since);
        final page = [
          ..._block(at(0), [60, 61, 0xFF, 0xFF]),
          ..._block(at(500), [0xFF, 0xFF]),
        ];

        run.page(since, page);
        run.empty(at(2));

        expect(run.result!.raw, page);
        expect(run.rounds.last, endsWith('from ${at(2).toIso8601String()}'));
      });
    });

    test('a compressed page is inflated, uploaded inflated and paged', () {
      fakeAsync((async) {
        final run = _Run(async, 0x57, since);
        final plain = _block(at(0), [for (var i = 0; i < 90; i++) 60 + i % 5]);
        final wire = ZLibEncoder().convert(plain);

        run.page(since, plain, wire: wire, expansion: const [0x01, 0x00]);
        run.empty(at(90));

        final result = run.result!;
        expect(result.raw, plain);
        expect(result.roundSegments.single.compressed, isTrue);
        expect(result.roundSegments.single.wireSize, wire.length);
        expect(run.rounds.last, endsWith('from ${at(90).toIso8601String()}'));
      });
    });

    test('a page of only padding is a normal stop', () {
      fakeAsync((async) {
        final run = _Run(async, 0x57, since);
        run.page(since, _block(at(0), [0xFF, 0xFF, 0xFF]));
        async.flushMicrotasks();

        expect(run.result!.outcome, TypeFetchOutcome.complete);
        expect(run.rounds, hasLength(1));
      });
    });
  });

  for (final code in [0x4C, 0x55]) {
    final name = '0x${code.toRadixString(16)}';
    final label = name.toUpperCase().replaceFirst('X', 'x');
    test('$label pages 5-byte records; next START is the last ts + 1 s', () {
      fakeAsync((async) {
        final run = _Run(async, code, since);
        final first = [
          ..._rec(at(0), 60),
          ..._rec(at(1), 61),
          ..._rec(at(5), 62),
        ];
        final second = _rec(at(30), 70);

        run.page(since, first);
        run.page(at(30), second);
        run.empty(at(31));

        final result = run.result!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, [...first, ...second]);
        expect(run.rounds, [
          '  request round 1: $name from ${since.toIso8601String()}',
          '  request round 2: $name from ${at(6).toIso8601String()}',
          '  request round 3: $name from ${at(31).toIso8601String()}',
        ]);
      });
    });
  }

  // Daily types (ticket 116): epoch-stamped records, ts u32 then tz and value.
  List<int> daily(DateTime t, int size) => [
    ..._u32(t),
    ...List.filled(size - 4, 0x11),
  ];
  for (final (code, size, advance) in [
    (0x3A, 6, 1),
    (0x3D, 6, 1),
    (0x4E, 9, 60),
  ]) {
    final name = '0x${code.toRadixString(16)}';
    test('$name pages $size-byte records; next START is the last ts + '
        '$advance s', () {
      fakeAsync((async) {
        final run = _Run(async, code, since);
        final first = [...daily(at(0), size), ...daily(at(7200), size)];

        run.page(since, first);
        run.empty(at(7200 + advance));

        expect(run.result!.raw, first);
        expect(run.rounds, [
          '  request round 1: $name from ${since.toIso8601String()}',
          '  request round 2: $name from '
              '${at(7200 + advance).toIso8601String()}',
        ]);
      });
    });
  }

  // Ticket 117: 0x4A nightly record and 0x27 events.
  test('0x4A pages 2896-byte records; next START is belongTime + 60 s', () {
    fakeAsync((async) {
      final run = _Run(async, 0x4A, since);
      final night = [..._u32(at(0)), ...List.filled(2892, 3)];
      final night2 = [..._u32(at(86400)), ...List.filled(2892, 4)];

      run.page(since, [...night, ...night2]);
      run.empty(at(86460));

      expect(run.rounds.last, endsWith('from ${at(86460).toIso8601String()}'));
    });
  });

  group('0x27 events', () {
    List<int> event(int sec) => [..._u32(at(sec)), ...List.filled(481, 5)];

    test('pages 485-byte records; next START is the last ts + 30 s', () {
      fakeAsync((async) {
        final run = _Run(async, 0x27, since);
        run.page(since, [...event(0), ...event(100)]);
        run.empty(at(130));

        expect(run.result!.outcome, TypeFetchOutcome.complete);
        expect(run.rounds.last, endsWith('from ${at(130).toIso8601String()}'));
      });
    });

    test('a version byte on each page is detected, kept and anchored per '
        'page', () {
      fakeAsync((async) {
        final run = _Run(async, 0x27, since);
        final first = [0x02, ...event(0)];
        final second = [0x02, ...event(100)];

        run.page(since, first);
        run.page(at(130), second);
        run.empty(at(130));

        final result = run.result!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, [...first, ...second]);
        expect(result.roundSegments.map((a) => a.byteOffset), [
          0,
          first.length,
        ]);
        expect(run.rounds[1], endsWith('from ${at(30).toIso8601String()}'));
      });
    });
  });

  test('0x3B is one round: the page is kept and no second START is sent', () {
    fakeAsync((async) {
      final run = _Run(async, 0x3B, since);
      final message = [0x20, 0xbf, 0x01, ..._u32(at(0))];

      run.page(since, message);
      async.flushMicrotasks();

      expect(run.result!.outcome, TypeFetchOutcome.complete);
      expect(run.result!.raw, message);
      expect(run.rounds, hasLength(1));
    });
  });

  // Ticket 121: 0x0D records are cut by their version byte.
  group('0x0D PAI pages', () {
    const sizes = {1: 69, 2: 97, 3: 97, 4: 99, 5: 102};
    List<int> pai(int version, DateTime t) => [
      version,
      ..._u32(t),
      ...List.filled(sizes[version]! - 5, 0x22),
    ];

    test('three pages are fetched in one sync, each next START the last '
        'record time + 1 s', () {
      fakeAsync((async) {
        final run = _Run(async, 0x0D, since);
        final one = pai(5, at(0));
        final two = pai(5, at(86400));
        final three = pai(5, at(172800));

        run.page(since, one);
        run.page(at(1), two);
        run.page(at(86401), three);
        run.empty(at(172801));

        final result = run.result!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, [...one, ...two, ...three]);
        expect(result.roundSegments, hasLength(3));
        expect(run.rounds.map((r) => r.split('from ').last), [
          since.toIso8601String(),
          at(1).toIso8601String(),
          at(86401).toIso8601String(),
          at(172801).toIso8601String(),
        ]);
      });
    });

    test('a mixed-version page is kept whole and paged by its last record', () {
      fakeAsync((async) {
        final run = _Run(async, 0x0D, since);
        final page = [
          ...pai(1, at(0)),
          ...pai(2, at(100)),
          ...pai(3, at(200)),
          ...pai(4, at(300)),
          ...pai(5, at(400)),
        ];

        run.page(since, page);
        run.empty(at(401));

        final result = run.result!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, page);
        expect(run.rounds.last, endsWith('from ${at(401).toIso8601String()}'));
      });
    });
  });

  // Ticket 122.
  group('types with no known layout', () {
    test('log status, size, header time and the first 64 bytes, then stop '
        'after one round', () {
      fakeAsync((async) {
        final run = _Run(async, 0x08, since);
        final page = [for (var i = 0; i < 100; i++) i];

        run.page(since, page);
        async.flushMicrotasks();

        expect(run.result!.outcome, TypeFetchOutcome.complete);
        expect(run.result!.raw, page);
        expect(run.rounds, hasLength(1));
        final first64 = [
          for (var i = 0; i < 64; i++) i.toRadixString(16).padLeft(2, '0'),
        ].join();
        expect(
          run.logs,
          contains(
            '  0x8 status 0x01 size 100 header ${since.toIso8601String()} '
            'first64 $first64',
          ),
        );
      });
    });

    test('an empty answer is logged with its size and header time', () {
      fakeAsync((async) {
        final run = _Run(async, 0x0B, since);

        run.empty(since);

        expect(run.result!.outcome, TypeFetchOutcome.complete);
        expect(
          run.logs.any((l) => l.contains('size 0') && l.contains('first64 ')),
          isTrue,
        );
      });
    });

    test('a refused START (status 3) is logged with its status and ends the '
        'type with no bytes', () {
      fakeAsync((async) {
        final run = _Run(async, 0x30, since);

        run.engine.onControl(_start(0, since, status: 0x03));
        async.flushMicrotasks();

        expect(run.result!.outcome, TypeFetchOutcome.refused);
        expect(run.result!.raw, isEmpty);
        expect(
          run.logs.any(
            (l) => l.contains('start rejected 0x3 (invalid parameter)'),
          ),
          isTrue,
        );
      });
    });
  });

  test('a push `11 46` arriving mid-transfer does not break the transfer', () {
    fakeAsync((async) {
      final run = _Run(async, 0x4C, since);
      final page = _rec(since, 60);

      run.engine.onControl(_start(page.length, since));
      run.engine.onControl(Uint8List.fromList([0x11, 0x46]));
      run.engine.onData(Uint8List.fromList([0, ...page]));
      run.engine.onControl(_completion(page));
      async.elapse(_window);
      run.engine.onControl(_ackReply);
      run.empty(at(1));

      expect(run.result!.outcome, TypeFetchOutcome.complete);
      expect(run.result!.raw, page);
    });
  });
}
