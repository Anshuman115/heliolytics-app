import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/strap/fetch/type_sync_engine.dart';
import 'package:heliolytics/strap/fetch/band_link_port.dart';
import 'package:heliolytics/strap/fetch/huami_time.dart';

void main() {
  test('logs every control reply in full while a fetch is active', () async {
    final logs = <String>[];
    final engine = TypeSyncEngine((_) async {}, log: logs.add);
    final since = DateTime(2026, 7, 12, 13, 42);

    final fetched = _fetch(engine, 0x01, since);
    final start = _startReply(expected: 1, start: since);
    engine.onControl(start);
    engine.onControl(Uint8List.fromList([0x10, 0x02, 0x01, 0xde, 0xad]));
    engine.abortDisconnected();
    await fetched;

    expect(
      logs.where((l) => l.startsWith('  ctrl 10010101000000ea07070c0d2a00')),
      hasLength(1),
    );
    expect(logs, contains('  ctrl 100201dead'));
  });

  group('stop reasons', () {
    final since = DateTime(2026, 6, 30, 12);
    final now = DateTime(2026, 7, 1, 12);
    TypeSyncEngine newEngine() => TypeSyncEngine((_) async {}, now: () => now);
    final complete = Uint8List.fromList([0x10, 0x02, 0x01]);

    test('a refused START reply is refused', () async {
      final engine = newEngine();
      final fetched = _fetch(engine, 0x01, since);
      engine.onControl(Uint8List.fromList([0x10, 0x01, 0x02, 0, 0, 0, 0]));
      final result = await fetched;
      expect(result.outcome, TypeFetchOutcome.refused);
      expect(result.raw, isEmpty);
    });

    test('an unreadable START reply is malformed', () async {
      final engine = newEngine();
      final fetched = _fetch(engine, 0x01, since);
      engine.onControl(Uint8List.fromList([0x10, 0x01, 0x01]));
      expect((await fetched).outcome, TypeFetchOutcome.malformed);
    });

    test('a refused completion reply is refused and keeps no bytes', () async {
      final engine = newEngine();
      final fetched = _fetch(engine, 0x01, since);
      engine.onControl(_startReply(expected: 1, start: since));
      engine.onData(Uint8List.fromList([0, 1, 2, 3, 4]));
      engine.onControl(Uint8List.fromList([0x10, 0x02, 0x00]));
      final result = await fetched;
      expect(result.outcome, TypeFetchOutcome.refused);
      expect(result.raw, isEmpty);
    });

    test('the round cap with a still-advancing cursor is pageBudget', () async {
      final engine = newEngine();
      final fetched = _fetch(engine, 0x01, since, maxRounds: 1);
      engine.onControl(_startReply(expected: 1, start: since));
      engine.onData(Uint8List.fromList([0, ...List.filled(240, 1)]));
      engine.onControl(complete);
      final result = await fetched;
      expect(result.outcome, TypeFetchOutcome.pageBudget);
      expect(result.raw, hasLength(240));
      expect(result.roundSegments, hasLength(1));
    });

    test('a single-round opaque type at the cap is complete', () async {
      final engine = newEngine();
      final fetched = _fetch(engine, 0x0D, since, maxRounds: 1);
      engine.onControl(_startReply(expected: 1, start: since));
      engine.onData(Uint8List.fromList([0, ...List.filled(10, 1)]));
      engine.onControl(complete);
      final result = await fetched;
      expect(result.outcome, TypeFetchOutcome.complete);
      expect(result.raw, hasLength(10));
    });

    test('a page that gives no later cursor is a normal stop', () async {
      final engine = newEngine();
      final fetched = _fetch(engine, 0x01, since);
      engine.onControl(_startReply(expected: 1, start: since));
      engine.onData(Uint8List.fromList([0, ...List.filled(12, 1)]));
      engine.onControl(complete);
      engine.onControl(_startReply(expected: 1, start: since));
      engine.onData(Uint8List.fromList([0, 9, 9, 9, 9]));
      engine.onControl(complete);
      final result = await fetched;
      expect(result.outcome, TypeFetchOutcome.complete);
      expect(result.raw, [...List.filled(12, 1), 9, 9, 9, 9]);
      expect(result.roundSegments, hasLength(2));
    });

    test('a page with no readable time is a normal stop', () async {
      final engine = newEngine();
      final fetched = _fetch(engine, 0x01, since);
      engine.onControl(_startReply(expected: 1, start: since));
      engine.onData(Uint8List.fromList([0, 1, 2, 3]));
      engine.onControl(complete);
      final result = await fetched;
      expect(result.outcome, TypeFetchOutcome.complete);
      expect(result.raw, [1, 2, 3]);
    });

    test('a caught-up type is complete', () async {
      final engine = TypeSyncEngine(
        (_) async {},
        now: () => since.add(const Duration(minutes: 3)),
      );
      final fetched = _fetch(engine, 0x01, since);
      engine.onControl(_startReply(expected: 1, start: since));
      engine.onData(Uint8List.fromList([0, ...List.filled(12, 1)]));
      engine.onControl(complete);
      final result = await fetched;
      expect(result.outcome, TypeFetchOutcome.complete);
      expect(result.raw, hasLength(12));
    });
  });

  for (final code in [0x05, 0x06]) {
    test(
      '0x${code.toRadixString(16).padLeft(2, '0')} uses selected range and keeps empty data',
      () async {
        final writes = <List<int>>[];
        final engine = TypeSyncEngine((bytes) async {
          writes.add(List<int>.from(bytes));
        });
        final since = DateTime(2026, 7, 12, 13, 42);

        final fetched = _fetch(engine, code, since);
        engine.onControl(
          Uint8List.fromList([
            0x10,
            0x01,
            0x01,
            0,
            0,
            0,
            0,
            0xea,
            0x07,
            7,
            12,
            13,
            42,
            0,
          ]),
        );

        final result = await fetched;
        expect(result.raw, isEmpty);
        expect(result.expected, 0);
        expect(result.roundStart, isNull);
        expect(writes, [
          [0x01, code, ...HuamiTime.fromDateTime(since)],
          [0x03, 0x09],
        ]);
      },
    );
  }

  test('0x06 pages from the final detail block timestamp', () async {
    final writes = <List<int>>[];
    final engine = TypeSyncEngine((bytes) async {
      writes.add(List<int>.from(bytes));
    });
    final since = DateTime(2026, 6, 26, 15);
    final roundStart = DateTime(2026, 6, 28, 16, 41, 30);
    final finalBlock = DateTime(2026, 6, 28, 17, 40, 21, 970);

    final fetched = _fetch(engine, 0x06, since);
    engine.onControl(_startReply(expected: 16, start: roundStart));
    engine.onData(Uint8List.fromList([0, ..._detailBlock(finalBlock)]));
    engine.onControl(Uint8List.fromList([0x10, 0x02, 0x01]));

    expect(writes.last, [
      0x01,
      0x06,
      ...HuamiTime.fromDateTime(finalBlock.add(const Duration(minutes: 1))),
    ]);

    engine.onControl(_startReply(expected: 0, start: finalBlock));
    final result = await fetched;
    expect(result.raw, isNotEmpty);
    expect(result.roundSegments, hasLength(1));
  });

  test(
    'two 0x25 rounds retain both version bytes, payload bits and exact catalog offsets',
    () async {
      final writes = <List<int>>[];
      final engine = TypeSyncEngine(
        (bytes) async => writes.add(List<int>.from(bytes)),
      );
      final firstTime = DateTime(2026, 1, 2, 8);
      final secondTime = firstTime.add(const Duration(hours: 1));
      Uint8List round(DateTime timestamp, int sample) {
        final bytes = Uint8List(66);
        bytes[0] = 2;
        ByteData.sublistView(
          bytes,
        ).setUint32(1, timestamp.millisecondsSinceEpoch ~/ 1000, Endian.little);
        bytes[5] = sample;
        return bytes;
      }

      final first = round(firstTime, 0xe4);
      final second = round(secondTime, 0xe1);
      final firstReply = _startReply(expected: 1, start: firstTime);
      final secondReply = _startReply(expected: 1, start: secondTime);
      final fetched = _fetch(
        engine,
        0x25,
        firstTime.subtract(const Duration(days: 1)),
        maxRounds: 2,
      );
      engine.onControl(firstReply);
      engine.onData(Uint8List.fromList([0, ...first]));
      engine.onControl(Uint8List.fromList([0x10, 2, 1]));
      expect(writes.last, [
        1,
        0x25,
        ...HuamiTime.fromDateTime(firstTime.add(const Duration(minutes: 1))),
      ]);
      engine.onControl(secondReply);
      engine.onData(Uint8List.fromList([0, ...second]));
      engine.onControl(Uint8List.fromList([0x10, 2, 1]));
      final result = await fetched;
      final raw = result.raw;
      expect(raw, [...first, ...second]);
      expect(raw[0], 2);
      expect(raw[66], 2);
      expect(raw[5], 0xe4);
      expect(raw[71], 0xe1);
      expect(result.roundSegments.map((segment) => segment.byteOffset), [
        0,
        66,
      ]);
      expect(result.roundSegments.map((segment) => segment.roundStart), [
        HuamiTime.parseStartDate(firstReply)!.start,
        HuamiTime.parseStartDate(secondReply)!.start,
      ]);
    },
  );

  test('timeout marks partial data as timed out', () async {
    final engine = TypeSyncEngine((_) async {});
    final fetched = _fetch(
      engine,
      0x01,
      DateTime(2026, 8, 23),
      timeout: const Duration(milliseconds: 5),
    );
    engine.onData(Uint8List.fromList([0, 1, 2, 3]));

    final result = await fetched;
    expect(result.raw, isEmpty);
    expect(result.outcome, TypeFetchOutcome.timedOut);
  });

  test('disconnect completes the active fetch immediately', () async {
    final engine = TypeSyncEngine((_) async {});
    final fetched = _fetch(
      engine,
      0x01,
      DateTime(2026, 8, 23),
      timeout: const Duration(days: 1),
    );
    engine.onData(Uint8List.fromList([0, 4, 5]));
    engine.abortDisconnected();

    final result = await fetched;
    expect(result.raw, isEmpty);
    expect(result.outcome, TypeFetchOutcome.disconnected);
  });
}

Future<TypeFetchResult> _fetch(
  TypeSyncEngine engine,
  int code,
  DateTime since, {
  int maxRounds = 20,
  Duration timeout = const Duration(seconds: 30),
}) => engine.fetchType(code, since, maxRounds: maxRounds, timeout: timeout);

Uint8List _startReply({required int expected, required DateTime start}) {
  return Uint8List.fromList([
    0x10,
    0x01,
    0x01,
    expected & 0xff,
    (expected >> 8) & 0xff,
    (expected >> 16) & 0xff,
    (expected >> 24) & 0xff,
    ...HuamiTime.fromDateTime(start),
  ]);
}

List<int> _detailBlock(DateTime timestamp) {
  final millis = timestamp.millisecondsSinceEpoch;
  return [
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
  ];
}
