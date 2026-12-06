import 'dart:async';
import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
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

    test('a refused START reply is refused', () {
      fakeAsync((async) {
        final engine = newEngine();
        final fetched = _capture(_fetch(engine, 0x01, since));
        engine.onControl(Uint8List.fromList([0x10, 0x01, 0x02, 0, 0, 0, 0]));
        async.flushMicrotasks();
        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.refused);
        expect(result.raw, isEmpty);
      });
    });

    test('an unreadable START reply is malformed', () {
      fakeAsync((async) {
        final engine = newEngine();
        final fetched = _capture(_fetch(engine, 0x01, since));
        engine.onControl(Uint8List.fromList([0x10, 0x01, 0x01]));
        async.flushMicrotasks();
        expect(fetched()!.outcome, TypeFetchOutcome.malformed);
      });
    });

    test('a refused completion reply is a bad page and keeps no bytes', () {
      fakeAsync((async) {
        final engine = newEngine();
        final fetched = _capture(_fetch(engine, 0x01, since));
        engine.onControl(_startReply(expected: 1, start: since));
        engine.onData(Uint8List.fromList([0, 1, 2, 3, 4]));
        engine.onControl(Uint8List.fromList([0x10, 0x02, 0x00]));
        async.elapse(_window);
        async.flushMicrotasks();
        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.badPage);
        expect(result.raw, isEmpty);
      });
    });

    test('the round cap with a still-advancing cursor is pageBudget', () {
      fakeAsync((async) {
        final engine = newEngine();
        final fetched = _capture(_fetch(engine, 0x01, since, maxRounds: 1));
        engine.onControl(_startReply(expected: 1, start: since));
        engine.onData(Uint8List.fromList([0, ...List.filled(240, 1)]));
        engine.onControl(complete);
        async.elapse(_window);
        async.flushMicrotasks();
        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.pageBudget);
        expect(result.raw, hasLength(240));
        expect(result.roundSegments, hasLength(1));
      });
    });

    test('a single-round opaque type at the cap is complete', () {
      fakeAsync((async) {
        final engine = newEngine();
        final fetched = _capture(_fetch(engine, 0x0D, since, maxRounds: 1));
        engine.onControl(_startReply(expected: 1, start: since));
        engine.onData(Uint8List.fromList([0, ...List.filled(10, 1)]));
        engine.onControl(complete);
        async.elapse(_window);
        async.flushMicrotasks();
        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, hasLength(10));
      });
    });

    test('a page that gives no later cursor is a normal stop', () {
      fakeAsync((async) {
        final engine = newEngine();
        final fetched = _capture(_fetch(engine, 0x01, since));
        engine.onControl(_startReply(expected: 1, start: since));
        engine.onData(Uint8List.fromList([0, ...List.filled(12, 1)]));
        engine.onControl(complete);
        async.elapse(_window);
        engine.onControl(_startReply(expected: 1, start: since));
        engine.onData(Uint8List.fromList([0, 9, 9, 9, 9]));
        engine.onControl(complete);
        async.elapse(_window);
        async.flushMicrotasks();
        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, [...List.filled(12, 1), 9, 9, 9, 9]);
        expect(result.roundSegments, hasLength(2));
      });
    });

    test('a page with no readable time is a normal stop', () {
      fakeAsync((async) {
        final engine = newEngine();
        final fetched = _capture(_fetch(engine, 0x01, since));
        engine.onControl(_startReply(expected: 1, start: since));
        engine.onData(Uint8List.fromList([0, 1, 2, 3]));
        engine.onControl(complete);
        async.elapse(_window);
        async.flushMicrotasks();
        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, [1, 2, 3]);
      });
    });

    test('a caught-up type is complete', () {
      fakeAsync((async) {
        final engine = TypeSyncEngine(
          (_) async {},
          now: () => since.add(const Duration(minutes: 3)),
        );
        final fetched = _capture(_fetch(engine, 0x01, since));
        engine.onControl(_startReply(expected: 1, start: since));
        engine.onData(Uint8List.fromList([0, ...List.filled(12, 1)]));
        engine.onControl(complete);
        async.elapse(_window);
        async.flushMicrotasks();
        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, hasLength(12));
      });
    });
  });

  group('packet sequence', () {
    final since = DateTime(2026, 6, 30, 12);
    final done = Uint8List.fromList([0x10, 0x02, 0x01]);
    Uint8List pkt(int index, List<int> payload) =>
        Uint8List.fromList([index, ...payload]);

    /// Runs one 0x0D page: START, [packets], completion, window. Returns the
    /// result and the writes made.
    (TypeFetchResult, List<List<int>>) page(
      List<Uint8List> packets, {
      Uint8List? completion,
      Duration wait = _window,
    }) {
      late TypeFetchResult result;
      final writes = <List<int>>[];
      fakeAsync((async) {
        final engine = TypeSyncEngine((b) async => writes.add(List.of(b)));
        final fetched = _capture(_fetch(engine, 0x0D, since, maxRounds: 1));
        engine.onControl(_startReply(expected: packets.length, start: since));
        packets.forEach(engine.onData);
        engine.onControl(completion ?? done);
        async.elapse(wait);
        async.flushMicrotasks();
        result = fetched()!;
      });
      return (result, writes);
    }

    test('in-order packets are accepted', () {
      final (r, _) = page([pkt(0, [1]), pkt(1, [2]), pkt(2, [3])]);
      expect(r.outcome, TypeFetchOutcome.complete);
      expect(r.raw, [1, 2, 3]);
    });

    test('an immediate byte-identical repeat is ignored', () {
      final (r, _) = page([pkt(0, [1]), pkt(1, [2]), pkt(1, [2]), pkt(2, [3])]);
      expect(r.outcome, TypeFetchOutcome.complete);
      expect(r.raw, [1, 2, 3]);
    });

    test('a skipped index is a bad page and keeps no bytes', () {
      final (r, writes) = page([pkt(0, [1]), pkt(2, [3])]);
      expect(r.outcome, TypeFetchOutcome.badPage);
      expect(r.raw, isEmpty);
      expect(writes.last, [0x03, 0x09]);
    });

    test('a repeated index with different bytes is a bad page', () {
      final (r, _) = page([pkt(0, [1]), pkt(0, [9])]);
      expect(r.outcome, TypeFetchOutcome.badPage);
      expect(r.raw, isEmpty);
    });

    test('a first packet that is not index 0 is a bad page', () {
      final (r, _) = page([pkt(1, [1])]);
      expect(r.outcome, TypeFetchOutcome.badPage);
    });

    test('indexes wrap from 255 to 0 within a page', () {
      final packets = [for (var i = 0; i < 257; i++) pkt(i & 0xFF, [i & 0x7F])];
      final (r, _) = page(packets);
      expect(r.outcome, TypeFetchOutcome.complete);
      expect(r.raw, hasLength(257));
    });

    test('any completion status other than 01 is a bad page', () {
      for (final status in [0x00, 0x02, 0x33]) {
        final (r, _) = page([
          pkt(0, [1]),
        ], completion: Uint8List.fromList([0x10, 0x02, status]));
        expect(r.outcome, TypeFetchOutcome.badPage, reason: '$status');
        expect(r.raw, isEmpty);
      }
    });

    test('the page is not accepted before the window closes', () {
      fakeAsync((async) {
        final writes = <List<int>>[];
        final engine = TypeSyncEngine((b) async => writes.add(List.of(b)));
        final fetched = _capture(_fetch(engine, 0x0D, since, maxRounds: 1));
        engine.onControl(_startReply(expected: 1, start: since));
        engine.onData(pkt(0, [1]));
        engine.onControl(done);
        async.elapse(const Duration(milliseconds: 299));
        expect(fetched(), isNull);
        expect(writes.where((w) => w[0] == 0x03), isEmpty);
        async.elapse(const Duration(milliseconds: 1));
        expect(fetched()?.outcome, TypeFetchOutcome.complete);
      });
    });

    test('completion before the last packet accepts the final packet', () {
      fakeAsync((async) {
        final engine = TypeSyncEngine((_) async {});
        final fetched = _capture(_fetch(engine, 0x0D, since, maxRounds: 1));
        engine.onControl(_startReply(expected: 2, start: since));
        engine.onData(pkt(0, [1]));
        engine.onControl(done);
        async.elapse(const Duration(milliseconds: 100));
        engine.onData(pkt(1, [2]));
        async.elapse(const Duration(milliseconds: 200));
        final r = fetched()!;
        expect(r.outcome, TypeFetchOutcome.complete);
        expect(r.raw, [1, 2]);
      });
    });

    test('a wrong-index packet inside the window fails the page', () {
      fakeAsync((async) {
        final engine = TypeSyncEngine((_) async {});
        final fetched = _capture(_fetch(engine, 0x0D, since, maxRounds: 1));
        engine.onControl(_startReply(expected: 2, start: since));
        engine.onData(pkt(0, [1]));
        engine.onControl(done);
        engine.onData(pkt(5, [2]));
        async.elapse(_window);
        expect(fetched()?.outcome, TypeFetchOutcome.badPage);
        expect(fetched()?.raw, isEmpty);
      });
    });

    test('an early completion whose final packet never arrives', () {
      // The CRC (step 8) is what reveals a missing tail. Until it is enforced
      // the page is accepted with the packets that arrived.
      final (r, _) = page([pkt(0, [1])], wait: _window * 2);
      expect(r.outcome, TypeFetchOutcome.complete);
      expect(r.raw, [1]);
    });

    test('a packet after the window closed is stale', () {
      fakeAsync((async) {
        final engine = TypeSyncEngine((_) async {});
        final fetched = _capture(_fetch(engine, 0x0D, since, maxRounds: 1));
        engine.onControl(_startReply(expected: 2, start: since));
        engine.onData(pkt(0, [1]));
        engine.onControl(done);
        async.elapse(_window);
        engine.onData(pkt(1, [2]));
        async.flushMicrotasks();
        expect(fetched()?.raw, [1]);
      });
    });
  });

  group('one exchange at a time', () {
    final since = DateTime(2026, 6, 30, 12);
    final done = Uint8List.fromList([0x10, 0x02, 0x01]);

    test('an old completion and packets cannot complete the next type', () {
      fakeAsync((async) {
        final writes = <List<int>>[];
        final engine = TypeSyncEngine((b) async => writes.add(List.of(b)));
        TypeFetchResult? a;
        TypeFetchResult? b;
        _fetch(
          engine,
          0x0D,
          since,
          timeout: const Duration(seconds: 5),
        ).then((r) => a = r);
        engine.onControl(_startReply(expected: 1, start: since));
        async.elapse(const Duration(seconds: 5));
        expect(a?.outcome, TypeFetchOutcome.timedOut);

        _fetch(engine, 0x0D, since, maxRounds: 1).then((r) => b = r);
        engine.onControl(done);
        engine.onData(Uint8List.fromList([0, 7, 7]));
        async.flushMicrotasks();
        expect(b, isNull);

        engine.onControl(_startReply(expected: 1, start: since));
        engine.onData(Uint8List.fromList([0, 1, 2, 3]));
        engine.onControl(done);
        async.elapse(_window);
        expect(b?.outcome, TypeFetchOutcome.complete);
        expect(b?.raw, [1, 2, 3]);
      });
    });

    test('a second START reply while fetching is ignored', () {
      fakeAsync((async) {
        final writes = <List<int>>[];
        final engine = TypeSyncEngine((b) async => writes.add(List.of(b)));
        _fetch(engine, 0x0D, since);
        engine.onControl(_startReply(expected: 1, start: since));
        engine.onControl(_startReply(expected: 1, start: since));
        async.flushMicrotasks();
        expect(writes.where((w) => w.length == 1 && w[0] == 0x02), hasLength(1));
      });
    });

    // Each case fails one control write: START (1), FETCH (2) or the final
    // ACK (2, after an empty START reply).
    for (final (name, failing, startCount) in [
      ('START', 1, 0),
      ('FETCH', 2, 1),
      ('final ACK', 2, 0),
    ]) {
      test('a failed $name write ends as writeFailed', () {
        fakeAsync((async) {
          var calls = 0;
          final engine = TypeSyncEngine((b) async {
            if (++calls == failing) throw StateError('write failed');
          });
          TypeFetchResult? result;
          _fetch(engine, 0x0D, since).then((r) => result = r);
          async.flushMicrotasks();
          if (failing > 1) {
            engine.onControl(_startReply(expected: startCount, start: since));
            async.flushMicrotasks();
          }
          expect(result?.outcome, TypeFetchOutcome.writeFailed);
        });
      });
    }

    test('a lost link fails every later fetch at once without writing', () async {
      final writes = <List<int>>[];
      final engine = TypeSyncEngine((b) async => writes.add(List.of(b)));
      engine.abortDisconnected();
      final result = await _fetch(engine, 0x01, since);
      expect(result.outcome, TypeFetchOutcome.disconnected);
      expect(writes, isEmpty);
    });

    test('the final ACK write resolves before the fetch completes', () {
      fakeAsync((async) {
        final ack = Completer<void>();
        final engine = TypeSyncEngine((b) {
          if (b.length == 2 && b[0] == 0x03) return ack.future;
          return Future<void>.value();
        });
        TypeFetchResult? result;
        _fetch(engine, 0x0D, since).then((r) => result = r);
        engine.onControl(_startReply(expected: 0, start: since));
        async.flushMicrotasks();
        expect(result, isNull);
        ack.complete();
        async.flushMicrotasks();
        expect(result?.outcome, TypeFetchOutcome.complete);
      });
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

  test('0x06 pages from the final detail block timestamp', () {
    fakeAsync((async) {
    final writes = <List<int>>[];
    final engine = TypeSyncEngine((bytes) async {
      writes.add(List<int>.from(bytes));
    });
    final since = DateTime(2026, 6, 26, 15);
    final roundStart = DateTime(2026, 6, 28, 16, 41, 30);
    final finalBlock = DateTime(2026, 6, 28, 17, 40, 21, 970);

    final fetched = _capture(_fetch(engine, 0x06, since));
    engine.onControl(_startReply(expected: 16, start: roundStart));
    engine.onData(Uint8List.fromList([0, ..._detailBlock(finalBlock)]));
    engine.onControl(Uint8List.fromList([0x10, 0x02, 0x01]));
    async.elapse(_window);

    expect(writes.last, [
      0x01,
      0x06,
      ...HuamiTime.fromDateTime(finalBlock.add(const Duration(minutes: 1))),
    ]);

    engine.onControl(_startReply(expected: 0, start: finalBlock));
    async.flushMicrotasks();
    final result = fetched()!;
    expect(result.raw, isNotEmpty);
    expect(result.roundSegments, hasLength(1));
    });
  });

  test(
    'two 0x25 rounds retain both version bytes, payload bits and exact catalog offsets',
    () {
      fakeAsync((async) {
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
      final fetched = _capture(
        _fetch(
          engine,
          0x25,
          firstTime.subtract(const Duration(days: 1)),
          maxRounds: 2,
        ),
      );
      engine.onControl(firstReply);
      engine.onData(Uint8List.fromList([0, ...first]));
      engine.onControl(Uint8List.fromList([0x10, 2, 1]));
      async.elapse(_window);
      expect(writes.last, [
        1,
        0x25,
        ...HuamiTime.fromDateTime(firstTime.add(const Duration(minutes: 1))),
      ]);
      engine.onControl(secondReply);
      engine.onData(Uint8List.fromList([0, ...second]));
      engine.onControl(Uint8List.fromList([0x10, 2, 1]));
      async.elapse(_window);
      final result = fetched()!;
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
      });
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

const _window = Duration(milliseconds: 300);

/// Captures the result of [fetched] for reading inside `fakeAsync`.
TypeFetchResult? Function() _capture(Future<TypeFetchResult> fetched) {
  TypeFetchResult? result;
  fetched.then((r) => result = r);
  return () => result;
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
