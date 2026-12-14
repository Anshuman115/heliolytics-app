import 'dart:io' show ZLibEncoder;
import 'dart:typed_data';

import 'package:archive/archive.dart' show getCrc32;
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/strap/fetch/type_sync_engine.dart';

/// Quarter-hours of the START header zone byte: +05:30.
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

/// A START reply whose wall clock is [start] shifted by [_tz], so the header
/// instant is [start] in any process time zone.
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

/// [times] as 65-byte epoch records behind one version byte 0x02.
List<int> _spo2Page(List<DateTime> times) => [
  0x02,
  for (final time in times) ...[
    for (var i = 0; i < 4; i++)
      ((time.millisecondsSinceEpoch ~/ 1000) >> (8 * i)) & 0xff,
    ...List.filled(61, 0),
  ],
];

TypeFetchResult? Function() _capture(Future<TypeFetchResult> fetched) {
  TypeFetchResult? result;
  fetched.then((r) => result = r);
  return () => result;
}

void main() {
  final since = DateTime.utc(2026, 6, 30, 6, 30);

  test('two version-led 0x25 pages give two anchors at their offsets', () {
    fakeAsync((async) {
      final engine = TypeSyncEngine((_) async {});
      final fetched = _capture(
        engine.fetchType(0x25, since, timeout: const Duration(hours: 1)),
      );
      final first = _spo2Page([since]);
      final secondStart = since.add(const Duration(minutes: 10));
      final second = _spo2Page([secondStart]);

      engine.onControl(_start(first.length, since));
      engine.onData(Uint8List.fromList([0, ...first]));
      engine.onControl(_completion(first));
      async.elapse(_window);
      engine.onControl(_ackReply);
      engine.onControl(_start(second.length, secondStart));
      engine.onData(Uint8List.fromList([0, ...second]));
      engine.onControl(_completion(second));
      async.elapse(_window);
      engine.onControl(_ackReply);
      engine.onControl(_start(0, secondStart));
      async.flushMicrotasks();

      final result = fetched()!;
      expect(result.outcome, TypeFetchOutcome.complete);
      expect(result.raw, [...first, ...second]);
      expect(result.roundSegments.map((a) => a.byteOffset), [
        0,
        first.length,
      ]);
      final anchor = result.roundSegments.last;
      expect(anchor.status, 0x01);
      expect(anchor.size, second.length);
      expect(anchor.headerTime, secondStart);
      expect(anchor.tzQuarterHours, _tz);
      expect(anchor.expansionHex, '');
      expect(anchor.compressed, isFalse);
      expect(anchor.wireSize, second.length);
      expect(anchor.toJson()['headerTime'], '2026-06-30T06:40:00.000Z');
    });
  });

  test('a compressed 0x57 page records the flag and the wire size', () {
    fakeAsync((async) {
      final engine = TypeSyncEngine((_) async {});
      final fetched = _capture(
        engine.fetchType(0x57, since, timeout: const Duration(hours: 1)),
      );
      final plain = [for (var i = 0; i < 40; i++) i % 3];
      final wire = ZLibEncoder().convert(plain);

      engine.onControl(
        _start(plain.length, since, expansion: const [0x01, 0xab]),
      );
      engine.onData(Uint8List.fromList([0, ...wire]));
      engine.onControl(_completion(wire));
      async.elapse(_window);
      async.flushMicrotasks();

      final result = fetched()!;
      expect(result.raw, plain);
      final anchor = result.roundSegments.single;
      expect(anchor.compressed, isTrue);
      expect(anchor.wireSize, wire.length);
      expect(anchor.wireSize, isNot(plain.length));
      expect(anchor.expansionHex, '01ab');
      expect(anchor.size, plain.length);
    });
  });

  for (final code in [0x07, 0x27, 0x2C]) {
    test('type 0x${code.toRadixString(16)} with no stride still gets an '
        'anchor', () {
      fakeAsync((async) {
        final engine = TypeSyncEngine((_) async {});
        final fetched = _capture(
          engine.fetchType(code, since, timeout: const Duration(hours: 1)),
        );

        engine.onControl(_start(8, since, expansion: const [0x00, 0x7f]));
        engine.onData(Uint8List.fromList([0, 1, 2, 3, 4, 5, 6, 7, 8]));
        engine.onControl(_completion([1, 2, 3, 4, 5, 6, 7, 8]));
        async.elapse(_window);
        async.flushMicrotasks();

        final anchor = fetched()!.roundSegments.single;
        expect(anchor.byteOffset, 0);
        expect(anchor.headerTime, since);
        expect(anchor.status, 0x01);
        expect(anchor.size, 8);
        expect(anchor.compressed, isFalse);
        expect(anchor.expansionHex, '007f');
      });
    });
  }

  // Ticket 124: the four AF types go through the same path as every other
  // type, each from its own cursor, and their START reply is kept.
  for (final (code, cursor) in [
    (0x08, DateTime.utc(2026, 7, 1, 1)),
    (0x0B, DateTime.utc(2026, 7, 2, 2)),
    (0x11, DateTime.utc(2026, 7, 3, 3)),
    (0x1E, DateTime.utc(2026, 7, 4, 4)),
  ]) {
    test('AF type 0x${code.toRadixString(16)} asks from its own cursor and '
        'keeps the START reply', () {
      fakeAsync((async) {
        final sent = <List<int>>[];
        final engine = TypeSyncEngine((cmd) async => sent.add(cmd));
        final fetched = _capture(
          engine.fetchType(code, cursor, timeout: const Duration(hours: 1)),
        );
        async.flushMicrotasks();

        expect(sent.single[1], code);
        final header = DateTime.utc(2026, 7, 5, 5);
        engine.onControl(_start(8, header, expansion: const [0x00, 0x7f]));
        engine.onData(Uint8List.fromList([0, 1, 2, 3, 4, 5, 6, 7, 8]));
        engine.onControl(_completion([1, 2, 3, 4, 5, 6, 7, 8]));
        async.elapse(_window);
        async.flushMicrotasks();

        final anchor = fetched()!.roundSegments.single;
        expect(anchor.status, 0x01);
        expect(anchor.size, 8);
        expect(anchor.headerTime, header);
        expect(anchor.expansionHex, '007f');
      });
    });
  }
}
