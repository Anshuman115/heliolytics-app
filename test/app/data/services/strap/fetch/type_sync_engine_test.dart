import 'dart:async';
import 'dart:io' show ZLibEncoder;
import 'dart:typed_data';

import 'package:archive/archive.dart' show getCrc32;
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/fetch/type_sync_engine.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/strap/fetch/huami_time.dart';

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
    TypeSyncEngine newEngine() => TypeSyncEngine((_) async {});
    final opaquePage = [for (var i = 1; i <= 10; i++) i];
    final complete = _completion(opaquePage);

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
        final fetched = _capture(_fetch(engine, 0x05, since));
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

    test('a single-round opaque type is complete', () {
      fakeAsync((async) {
        final engine = newEngine();
        final fetched = _capture(_fetch(engine, 0x0D, since));
        engine.onControl(_startReply(expected: 1, start: since));
        engine.onData(Uint8List.fromList([0, ...opaquePage]));
        engine.onControl(complete);
        async.elapse(_window);
        async.flushMicrotasks();
        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, opaquePage);
      });
    });

    test('a type with 500 pages is fetched to the end', () {
      fakeAsync((async) {
        final engine = newEngine();
        final fetched = _capture(
          _fetch(
            engine,
            0x01,
            since,
            timeout: const Duration(hours: 1),
          ),
        );
        final page = List.filled(12, 1);
        var cursor = since;
        for (var round = 0; round < 500; round++) {
          engine.onControl(_startReply(expected: 1, start: cursor));
          engine.onData(Uint8List.fromList([0, ...page]));
          engine.onControl(_completion(page));
          async.elapse(_window);
          engine.onControl(_ackReply);
          cursor = cursor.add(const Duration(minutes: 3));
        }
        engine.onControl(_startReply(expected: 0, start: cursor));
        async.flushMicrotasks();
        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, hasLength(500 * 12));
      });
    });

    test('each round reports the cursor it starts from', () {
      fakeAsync((async) {
        final engine = newEngine();
        final cursors = <DateTime>[];
        final fetched = _capture(
          engine.fetchType(
            0x01,
            since,
            timeout: const Duration(hours: 1),
            onRound: cursors.add,
          ),
        );
        final page = List.filled(12, 1);
        var cursor = since;
        for (var round = 0; round < 3; round++) {
          engine.onControl(_startReply(expected: 1, start: cursor));
          engine.onData(Uint8List.fromList([0, ...page]));
          engine.onControl(_completion(page));
          async.elapse(_window);
          engine.onControl(_ackReply);
          cursor = cursor.add(const Duration(minutes: 3));
        }
        engine.onControl(_startReply(expected: 0, start: cursor));
        async.flushMicrotasks();

        expect(fetched()!.outcome, TypeFetchOutcome.complete);
        expect(cursors, hasLength(4));
        expect(cursors.first, since);
        for (var i = 1; i < cursors.length; i++) {
          expect(cursors[i].isAfter(cursors[i - 1]), isTrue);
        }
      });
    });

    test('a page whose next START is 10 s before now still continues', () {
      fakeAsync((async) {
        final writes = <List<int>>[];
        final engine = TypeSyncEngine((b) async => writes.add(List.of(b)));
        final now = DateTime.now();
        final start = now.subtract(const Duration(hours: 1));
        final next = now.subtract(const Duration(seconds: 10));
        final fetched = _capture(_fetch(engine, 0x01, start));
        engine.onControl(
          _startReply(
            expected: 1,
            start: next.subtract(const Duration(minutes: 3)),
          ),
        );
        engine.onData(Uint8List.fromList([0, ...List.filled(12, 1)]));
        engine.onControl(_completion(List.filled(12, 1)));
        async.elapse(_window);
        engine.onControl(_ackReply);
        expect(writes.where((w) => w[0] == 0x01), hasLength(2));
        engine.onControl(
          _startReply(expected: 0, start: next.add(const Duration(minutes: 3))),
        );
        async.flushMicrotasks();
        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, hasLength(12));
      });
    });

    test('a page that gives no later cursor is a normal stop', () {
      fakeAsync((async) {
        final engine = newEngine();
        final firstPage = _epochPayload([since], 6);
        final fetched = _capture(_fetch(engine, 0x3A, since));
        engine.onControl(_startReply(expected: 1, start: since));
        engine.onData(Uint8List.fromList([0, ...firstPage]));
        engine.onControl(_completion(firstPage));
        async.elapse(_window);
        engine.onControl(_ackReply);
        final secondPage = List.filled(6, 0);
        final next = since.add(const Duration(seconds: 1));
        engine.onControl(_startReply(expected: 1, start: next));
        engine.onData(Uint8List.fromList([0, ...secondPage]));
        engine.onControl(_completion(secondPage));
        async.elapse(_window);
        async.flushMicrotasks();
        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, [...firstPage, ...secondPage]);
        expect(result.roundSegments, hasLength(2));
      });
    });

    test('a page with no readable time is a normal stop', () {
      fakeAsync((async) {
        final engine = newEngine();
        final fetched = _capture(_fetch(engine, 0x0D, since));
        engine.onControl(_startReply(expected: 3, start: since));
        engine.onData(Uint8List.fromList([0, 1, 2, 3]));
        engine.onControl(_completion([1, 2, 3]));
        async.elapse(_window);
        async.flushMicrotasks();
        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, [1, 2, 3]);
      });
    });

    test('a caught-up type is complete', () {
      fakeAsync((async) {
        final engine = newEngine();
        final fetched = _capture(_fetch(engine, 0x01, since));
        engine.onControl(_startReply(expected: 1, start: since));
        engine.onData(Uint8List.fromList([0, ...List.filled(12, 1)]));
        engine.onControl(_completion(List.filled(12, 1)));
        async.elapse(_window);
        engine.onControl(_ackReply);
        engine.onControl(
          _startReply(expected: 0, start: since.add(const Duration(minutes: 3))),
        );
        async.flushMicrotasks();
        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, hasLength(12));
      });
    });
  });

  group('packet sequence', () {
    final since = DateTime(2026, 6, 30, 12);
    Uint8List pkt(int index, List<int> payload) =>
        Uint8List.fromList([index, ...payload]);

    /// Runs one 0x0D page: START, [packets], completion, window. Returns the
    /// result and the writes made.
    (TypeFetchResult, List<List<int>>) page(
      List<Uint8List> packets, {
      int code = 0x0D,
      int? expected,
      Uint8List? completion,
      Duration wait = _window,
    }) {
      late TypeFetchResult result;
      final writes = <List<int>>[];
      fakeAsync((async) {
        final engine = TypeSyncEngine((b) async => writes.add(List.of(b)));
        final fetched = _capture(_fetch(engine, code, since));
        engine.onControl(
          _startReply(expected: expected ?? packets.length, start: since),
        );
        packets.forEach(engine.onData);
        engine.onControl(completion ?? _completion(_wire(packets)));
        async.elapse(wait);
        async.flushMicrotasks();
        result = fetched()!;
      });
      return (result, writes);
    }

    test('in-order packets are accepted', () {
      final (r, _) = page([
        pkt(0, [1]),
        pkt(1, [2]),
        pkt(2, [3]),
      ]);
      expect(r.outcome, TypeFetchOutcome.complete);
      expect(r.raw, [1, 2, 3]);
    });

    test('an immediate byte-identical repeat is ignored', () {
      final (r, _) = page([
        pkt(0, [1]),
        pkt(1, [2]),
        pkt(1, [2]),
        pkt(2, [3]),
      ], expected: 3, completion: _completion([1, 2, 3]));
      expect(r.outcome, TypeFetchOutcome.complete);
      expect(r.raw, [1, 2, 3]);
    });

    test('a skipped index is a bad page and keeps no bytes', () {
      final (r, writes) = page([
        pkt(0, [1]),
        pkt(2, [3]),
      ], code: 0x05);
      expect(r.outcome, TypeFetchOutcome.badPage);
      expect(r.raw, isEmpty);
      expect(writes.last, [0x03, 0x06]);
    });

    test('a repeated index with different bytes is a bad page', () {
      final (r, _) = page([
        pkt(0, [1]),
        pkt(0, [9]),
      ], code: 0x05);
      expect(r.outcome, TypeFetchOutcome.badPage);
      expect(r.raw, isEmpty);
    });

    test('a first packet that is not index 0 is a bad page', () {
      final (r, _) = page([
        pkt(1, [1]),
      ], code: 0x05);
      expect(r.outcome, TypeFetchOutcome.badPage);
    });

    test('indexes wrap from 255 to 0 within a page', () {
      final packets = [
        for (var i = 0; i < 257; i++) pkt(i & 0xFF, [i & 0x7F]),
      ];
      final (r, _) = page(packets);
      expect(r.outcome, TypeFetchOutcome.complete);
      expect(r.raw, hasLength(257));
    });

    test('any completion status other than 01 is a bad page', () {
      for (final status in [0x00, 0x02, 0x33]) {
        final (r, _) = page(
          [
            pkt(0, [1]),
          ],
          code: 0x05,
          completion: Uint8List.fromList([0x10, 0x02, status]),
        );
        expect(r.outcome, TypeFetchOutcome.badPage, reason: '$status');
        expect(r.raw, isEmpty);
      }
    });

    test('the page is not accepted before the window closes', () {
      fakeAsync((async) {
        final writes = <List<int>>[];
        final engine = TypeSyncEngine((b) async => writes.add(List.of(b)));
        final fetched = _capture(_fetch(engine, 0x0D, since));
        engine.onControl(_startReply(expected: 1, start: since));
        engine.onData(pkt(0, [1]));
        engine.onControl(_completion([1]));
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
        final fetched = _capture(_fetch(engine, 0x0D, since));
        engine.onControl(_startReply(expected: 2, start: since));
        engine.onData(pkt(0, [1]));
        engine.onControl(_completion([1, 2]));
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
        final fetched = _capture(_fetch(engine, 0x05, since));
        engine.onControl(_startReply(expected: 2, start: since));
        engine.onData(pkt(0, [1]));
        engine.onControl(_completion([1, 2]));
        engine.onData(pkt(5, [2]));
        async.elapse(_window);
        expect(fetched()?.outcome, TypeFetchOutcome.badPage);
        expect(fetched()?.raw, isEmpty);
      });
    });

    test('an early completion whose final packet never arrives is retried', () {
      // The completion says two packets but only the first arrived, so the
      // CRC over the page fails at the window and the page is not accepted
      // short.
      late TypeFetchResult result;
      final writes = <List<int>>[];
      fakeAsync((async) {
        final engine = TypeSyncEngine((b) async => writes.add(List.of(b)));
        final fetched = _capture(_fetch(engine, 0x0D, since));
        engine.onControl(_startReply(expected: 2, start: since));
        engine.onData(pkt(0, [1]));
        engine.onControl(_completion([1, 2]));
        async.elapse(_window);
        expect(fetched(), isNull);
        expect(writes.last, [0x03, 0x08]);
        engine.onControl(_ackReply);
        expect(writes.last, [0x01, 0x0D, ...HuamiTime.fromDateTime(since)]);
        engine.onControl(_startReply(expected: 2, start: since));
        engine.onData(pkt(0, [1]));
        engine.onData(pkt(1, [2]));
        engine.onControl(_completion([1, 2]));
        async.elapse(_window);
        result = fetched()!;
      });
      expect(result.outcome, TypeFetchOutcome.complete);
      expect(result.raw, [1, 2]);
    });

    test('a packet after the window closed is stale', () {
      fakeAsync((async) {
        final engine = TypeSyncEngine((_) async {});
        final fetched = _capture(_fetch(engine, 0x0D, since));
        engine.onControl(_startReply(expected: 1, start: since));
        engine.onData(pkt(0, [1]));
        engine.onControl(_completion([1]));
        async.elapse(_window);
        engine.onData(pkt(1, [2]));
        async.flushMicrotasks();
        expect(fetched()?.raw, [1]);
      });
    });
  });

  group('same-cursor retry', () {
    final since = DateTime(2026, 6, 30, 12);
    const idle = Duration(seconds: 20);
    List<int> startBytes(int code, DateTime at) => [
      0x01,
      code,
      ...HuamiTime.fromDateTime(at),
    ];
    List<int> bytesPage(int n) => List.filled(n, 1);

    ({TypeSyncEngine engine, List<List<int>> writes, List<String> logs})
    newEngine() {
      final writes = <List<int>>[];
      final logs = <String>[];
      return (
        engine: TypeSyncEngine(
          (b) async => writes.add(List.of(b)),
          log: logs.add,
        ),
        writes: writes,
        logs: logs,
      );
    }

    test('no START reply for 20 s retries the same START', () {
      fakeAsync((async) {
        final e = newEngine();
        _fetch(e.engine, 0x01, since);
        async.elapse(idle);
        expect(e.writes, [startBytes(0x01, since), [0x03, 0x32]]);
        e.engine.onControl(_ackReply);
        expect(e.writes.last, startBytes(0x01, since));
      });
    });

    test('packets 15 s apart do not trip the idle timer', () {
      fakeAsync((async) {
        final e = newEngine();
        final fetched = _capture(
          _fetch(
            e.engine,
            0x0D,
            since,
            timeout: const Duration(hours: 1),
          ),
        );
        e.engine.onControl(_startReply(expected: 2, start: since));
        async.elapse(const Duration(seconds: 15));
        e.engine.onData(Uint8List.fromList([0, 1]));
        async.elapse(const Duration(seconds: 15));
        e.engine.onData(Uint8List.fromList([1, 2]));
        async.elapse(const Duration(seconds: 15));
        e.engine.onControl(_completion([1, 2]));
        async.elapse(_window);
        expect(fetched()?.outcome, TypeFetchOutcome.complete);
        expect(fetched()?.raw, [1, 2]);
        expect(e.writes.where((w) => w[0] == 0x01), hasLength(1));
      });
    });

    test('21 s of silence mid-page fails the exchange and retries it', () {
      fakeAsync((async) {
        final e = newEngine();
        _fetch(e.engine, 0x0D, since);
        e.engine.onControl(_startReply(expected: 3, start: since));
        e.engine.onData(Uint8List.fromList([0, 1]));
        async.elapse(const Duration(seconds: 21));
        expect(e.writes.last, [0x03, 0x32]);
        e.engine.onControl(_ackReply);
        expect(e.writes.last, startBytes(0x0D, since));
      });
    });

    test('a bad page then a good retry equals a clean run', () {
      fakeAsync((async) {
        final e = newEngine();
        final fetched = _capture(_fetch(e.engine, 0x0D, since));
        e.engine.onControl(_startReply(expected: 2, start: since));
        e.engine.onData(Uint8List.fromList([0, 5]));
        e.engine.onData(Uint8List.fromList([2, 6]));
        e.engine.onControl(_completion([5, 6]));
        async.elapse(_window);
        expect(fetched(), isNull);
        e.engine.onControl(_ackReply);
        e.engine.onControl(_startReply(expected: 2, start: since));
        e.engine.onData(Uint8List.fromList([0, 1]));
        e.engine.onData(Uint8List.fromList([1, 2]));
        e.engine.onControl(_completion([1, 2]));
        async.elapse(_window);
        final r = fetched()!;
        expect(r.outcome, TypeFetchOutcome.complete);
        expect(r.raw, [1, 2]);
        expect(r.roundSegments.map((a) => a.byteOffset), [0]);
        expect(e.writes.where((w) => w[0] == 0x01), [
          startBytes(0x0D, since),
          startBytes(0x0D, since),
        ]);
      });
    });

    test('three failures across two pages are badPage with page 1 kept', () {
      fakeAsync((async) {
        final e = newEngine();
        final fetched = _capture(
          _fetch(e.engine, 0x01, since, timeout: const Duration(hours: 1)),
        );
        Uint8List page(int n) => Uint8List.fromList([0, ...bytesPage(n)]);
        // Page 1: one bad exchange, then a good retry.
        e.engine.onControl(_startReply(expected: 1, start: since));
        e.engine.onData(Uint8List.fromList([3, 1]));
        e.engine.onControl(_completion(bytesPage(1)));
        async.elapse(_window);
        e.engine.onControl(_ackReply);
        e.engine.onControl(_startReply(expected: 1, start: since));
        e.engine.onData(page(12));
        e.engine.onControl(_completion(bytesPage(12)));
        async.elapse(_window);
        e.engine.onControl(_ackReply);
        final next = since.add(const Duration(minutes: 3));
        // Page 2: two silent exchanges.
        e.engine.onControl(_startReply(expected: 1, start: next));
        async.elapse(idle);
        e.engine.onControl(_ackReply);
        e.engine.onControl(_startReply(expected: 1, start: next));
        async.elapse(idle);
        final r = fetched()!;
        expect(r.outcome, TypeFetchOutcome.badPage);
        expect(r.raw, bytesPage(12));
        expect(r.roundSegments, hasLength(1));
      });
    });

    test('retries do not count as rounds', () {
      fakeAsync((async) {
        final e = newEngine();
        final fetched = _capture(_fetch(e.engine, 0x01, since));
        e.engine.onControl(_startReply(expected: 1, start: since));
        e.engine.onData(Uint8List.fromList([4, 1]));
        e.engine.onControl(_completion(bytesPage(1)));
        async.elapse(_window);
        e.engine.onControl(_ackReply);
        e.engine.onControl(_startReply(expected: 1, start: since));
        e.engine.onData(Uint8List.fromList([0, ...bytesPage(12)]));
        e.engine.onControl(_completion(bytesPage(12)));
        async.elapse(_window);
        e.engine.onControl(_ackReply);
        final next = since.add(const Duration(minutes: 3));
        e.engine.onControl(_startReply(expected: 1, start: next));
        e.engine.onData(Uint8List.fromList([0, ...bytesPage(12)]));
        e.engine.onControl(_completion(bytesPage(12)));
        async.elapse(_window);
        expect(
          e.logs,
          contains(
            '  request round 2: 0x1 from ${next.toUtc().toIso8601String()}',
          ),
        );
        e.engine.onControl(_ackReply);
        e.engine.onControl(
          _startReply(expected: 0, start: next.add(const Duration(minutes: 3))),
        );
        async.flushMicrotasks();
        final r = fetched()!;
        expect(r.outcome, TypeFetchOutcome.complete);
        expect(r.raw, hasLength(24));
      });
    });

    test('0x05 allows no same-page retry', () {
      fakeAsync((async) {
        final e = newEngine();
        final fetched = _capture(_fetch(e.engine, 0x05, since));
        e.engine.onControl(_startReply(expected: 1, start: since));
        async.elapse(idle);
        expect(fetched()?.outcome, TypeFetchOutcome.badPage);
        expect(e.writes.where((w) => w[0] == 0x01), hasLength(1));
      });
    });

    test('a refused or unreadable START is not retried', () {
      for (final reply in [
        Uint8List.fromList([0x10, 0x01, 0x02, 0, 0, 0, 0]),
        Uint8List.fromList([0x10, 0x01, 0x01]),
      ]) {
        fakeAsync((async) {
          final e = newEngine();
          _fetch(e.engine, 0x01, since);
          e.engine.onControl(reply);
          async.elapse(const Duration(minutes: 2));
          expect(e.writes, [startBytes(0x01, since)]);
        });
      }
    });

    test('the per-type deadline still wins over the idle timer', () {
      fakeAsync((async) {
        final e = newEngine();
        final fetched = _capture(
          _fetch(e.engine, 0x01, since, timeout: const Duration(seconds: 10)),
        );
        async.elapse(const Duration(seconds: 30));
        expect(fetched()?.outcome, TypeFetchOutcome.timedOut);
        expect(e.writes.where((w) => w[0] == 0x01), hasLength(1));
        expect(e.writes.last, [0x03, 0x32]);
      });
    });
  });

  group('ack reply wait', () {
    final since = DateTime(2026, 6, 30, 12);
    const idle = Duration(seconds: 20);
    List<int> startBytes(int code, DateTime at) => [
      0x01,
      code,
      ...HuamiTime.fromDateTime(at),
    ];

    ({TypeSyncEngine engine, List<List<int>> writes, List<String> logs})
    newEngine() {
      final writes = <List<int>>[];
      final logs = <String>[];
      return (
        engine: TypeSyncEngine(
          (b) async => writes.add(List.of(b)),
          log: logs.add,
        ),
        writes: writes,
        logs: logs,
      );
    }

    /// Starts a 0x01 fetch, delivers one accepted page and leaves the engine
    /// waiting for the strap's reply to its ACK.
    ({TypeSyncEngine engine, List<List<int>> writes, List<String> logs})
    afterPage(FakeAsync async) {
      final e = newEngine();
      _fetch(e.engine, 0x01, since);
      e.engine.onControl(_startReply(expected: 1, start: since));
      e.engine.onData(Uint8List.fromList([0, ...List.filled(12, 1)]));
      e.engine.onControl(_completion(List.filled(12, 1)));
      async.elapse(_window);
      expect(e.writes.last, [0x03, 0x01]);
      return e;
    }

    test('the next START waits for the ACK reply', () {
      fakeAsync((async) {
        final e = afterPage(async);
        async.elapse(idle - const Duration(seconds: 1));
        expect(e.writes.where((w) => w[0] == 0x01), hasLength(1));

        e.engine.onControl(_ackReply);
        expect(e.writes.where((w) => w[0] == 0x01), [
          startBytes(0x01, since),
          startBytes(0x01, since.add(const Duration(minutes: 3))),
        ]);
        e.engine.onControl(
          _startReply(
            expected: 0,
            start: since.add(const Duration(minutes: 3)),
          ),
        );
        async.flushMicrotasks();
      });
    });

    test('no ACK reply sends the START at 20 s and logs the timeout', () {
      fakeAsync((async) {
        final e = afterPage(async);
        async.elapse(idle);
        expect(e.writes.where((w) => w[0] == 0x01), hasLength(2));
        expect(e.logs, contains('  ack reply timed out'));
      });
    });

    test('a late ACK reply sends no second START', () {
      fakeAsync((async) {
        final e = afterPage(async);
        async.elapse(idle);
        expect(e.writes.where((w) => w[0] == 0x01), hasLength(2));

        e.engine.onControl(_ackReply);
        expect(e.writes.where((w) => w[0] == 0x01), hasLength(2));
        expect(e.logs, contains('  ack reply ignored'));
      });
    });

    test('the final ACK completes the job without waiting', () {
      fakeAsync((async) {
        final e = newEngine();
        final fetched = _capture(_fetch(e.engine, 0x0D, since));
        e.engine.onControl(_startReply(expected: 1, start: since));
        e.engine.onData(Uint8List.fromList([0, 1, 2, 3]));
        e.engine.onControl(_completion([1, 2, 3]));
        async.elapse(_window);

        expect(fetched()?.outcome, TypeFetchOutcome.complete);
        expect(e.writes.last, [0x03, 0x01]);
        async.elapse(idle);
        expect(e.writes.where((w) => w[0] == 0x01), hasLength(1));
      });
    });
  });

  group('START reply rules', () {
    final since = DateTime(2026, 6, 30, 12);

    List<int> startBytes(int code, DateTime at) => [
      0x01,
      code,
      ...HuamiTime.fromDateTime(at),
    ];

    ({TypeSyncEngine engine, List<List<int>> writes, List<String> logs})
    newEngine() {
      final writes = <List<int>>[];
      final logs = <String>[];
      return (
        engine: TypeSyncEngine(
          (b) async => writes.add(List.of(b)),
          log: logs.add,
        ),
        writes: writes,
        logs: logs,
      );
    }

    test('a 33 START status acknowledges and stops as fastCharge', () async {
      final e = newEngine();
      final fetched = _fetch(e.engine, 0x01, since);
      e.engine.onControl(
        Uint8List.fromList([0x10, 0x01, 0x33, 0, 0, 0, 0]),
      );

      final result = await fetched;
      expect(result.outcome, TypeFetchOutcome.fastCharge);
      expect(result.raw, isEmpty);
      expect(e.writes, [
        startBytes(0x01, since),
        [0x03, 0x04],
      ]);
      expect(
        e.logs,
        contains('  finish 0x1: start rejected 0x33 (fast-recharge mode)'),
      );
      expect(
        e.logs,
        contains(
          "The strap is in fast-charge mode. Sync again once it's off.",
        ),
      );
    });

    test('another refusal writes nothing and names the status', () async {
      final e = newEngine();
      final fetched = _fetch(e.engine, 0x01, since);
      e.engine.onControl(
        Uint8List.fromList([0x10, 0x01, 0x03, 0, 0, 0, 0]),
      );

      final result = await fetched;
      expect(result.outcome, TypeFetchOutcome.refused);
      expect(e.writes, [startBytes(0x01, since)]);
      expect(
        e.logs,
        contains('  finish 0x1: start rejected 0x3 (invalid parameter)'),
      );
    });

    test('an unknown refusal status prints as unknown hex', () async {
      final e = newEngine();
      final fetched = _fetch(e.engine, 0x01, since);
      e.engine.onControl(
        Uint8List.fromList([0x10, 0x01, 0x7f, 0, 0, 0, 0]),
      );

      final result = await fetched;
      expect(result.outcome, TypeFetchOutcome.refused);
      expect(
        e.logs,
        contains('  finish 0x1: start rejected 0x7f (unknown 0x7f)'),
      );
    });

    test('a non-advancing header stops the type as cyclic', () {
      fakeAsync((async) {
        final e = newEngine();
        final fetched = _capture(_fetch(e.engine, 0x01, since));
        e.engine.onControl(_startReply(expected: 1, start: since));
        e.engine.onData(Uint8List.fromList([0, ...List.filled(12, 1)]));
        e.engine.onControl(_completion(List.filled(12, 1)));
        async.elapse(_window);
        e.engine.onControl(_ackReply);

        final oldHeader = since.subtract(const Duration(hours: 1));
        final second = _startReply(expected: 1, start: oldHeader);
        e.engine.onControl(second);
        final newTime = HuamiTime.parseStartDate(second)!.start!;
        final previousTime = HuamiTime.parseStartDate(
          _startReply(expected: 1, start: since),
        )!.start!;
        expect(
          e.logs,
          contains(
            '  cyclic page suspected (header '
            '${newTime.toIso8601String()} <= '
            '${previousTime.toIso8601String()})',
          ),
        );
        async.flushMicrotasks();

        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.cyclic);
        expect(result.raw, hasLength(12));
        expect(result.roundSegments, hasLength(1));
        expect(e.writes.where((w) => w[0] == 0x02), hasLength(1));
        expect(e.writes.last, [0x03, 0x04]);
      });
    });

    test('a same-cursor retry is not checked for cycling', () {
      fakeAsync((async) {
        final e = newEngine();
        final fetched = _capture(
          _fetch(e.engine, 0x01, since, timeout: const Duration(hours: 1)),
        );
        e.engine.onControl(_startReply(expected: 1, start: since));
        e.engine.onData(Uint8List.fromList([0, ...List.filled(12, 1)]));
        e.engine.onControl(_completion(List.filled(12, 1)));
        async.elapse(_window);
        e.engine.onControl(_ackReply);

        // Round 2 fails, so it is retried at the same cursor with a header
        // older than the accepted page.
        e.engine.onControl(
          _startReply(
            expected: 1,
            start: since.add(const Duration(minutes: 3)),
          ),
        );
        e.engine.onData(Uint8List.fromList([3, 1]));
        e.engine.onControl(_completion([1]));
        async.elapse(_window);
        e.engine.onControl(_ackReply);
        e.engine.onControl(
          _startReply(
            expected: 1,
            start: since.subtract(const Duration(hours: 1)),
          ),
        );
        e.engine.onData(Uint8List.fromList([0, ...List.filled(12, 1)]));
        e.engine.onControl(_completion(List.filled(12, 1)));
        async.elapse(_window);

        expect(
          e.logs.where((l) => l.contains('cyclic page suspected')),
          isEmpty,
        );
        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, hasLength(24));
      });
    });

    test('workout types are not checked for cycling', () {
      fakeAsync((async) {
        final e = newEngine();
        final block = DateTime(2026, 6, 30, 18);
        final fetched = _capture(_fetch(e.engine, 0x06, since));
        e.engine.onControl(
          _startReply(expected: 1, start: block),
        );
        final firstBlock = _detailBlock(block);
        e.engine.onData(Uint8List.fromList([0, ...firstBlock]));
        e.engine.onControl(_completion(firstBlock));
        async.elapse(_window);
        e.engine.onControl(_ackReply);

        e.engine.onControl(
          _startReply(
            expected: 1,
            start: block.subtract(const Duration(hours: 2)),
          ),
        );
        expect(
          e.logs.where((l) => l.contains('cyclic page suspected')),
          isEmpty,
        );
        final secondBlock = _detailBlock(block.add(const Duration(minutes: 2)));
        e.engine.onData(Uint8List.fromList([0, ...secondBlock]));
        e.engine.onControl(_completion(secondBlock));
        async.elapse(_window);
        e.engine.onControl(_ackReply);

        e.engine.onControl(
          _startReply(
            expected: 0,
            start: block.add(const Duration(minutes: 2, seconds: 1)),
          ),
        );
        async.flushMicrotasks();
        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, hasLength(32));
      });
    });
  });

  group('workout cursor', () {
    // The June dump: the 0x05 summary start and the 0x46 track id are
    // 2026-06-22T02:20:16Z (research/06 sections 3c and 3d).
    final trackId = DateTime.utc(2026, 6, 22, 2, 20, 16);

    ({TypeSyncEngine engine, List<List<int>> writes, List<String> logs})
    newEngine() {
      final writes = <List<int>>[];
      final logs = <String>[];
      return (
        engine: TypeSyncEngine(
          (b) async => writes.add(List.of(b)),
          log: logs.add,
        ),
        writes: writes,
        logs: logs,
      );
    }

    test('0x05 asks for the stored track id plus one second in UTC', () {
      fakeAsync((async) {
        final e = newEngine();
        final fetched = _capture(
          _fetch(
            e.engine,
            0x05,
            trackId,
            timeout: const Duration(hours: 1),
          ),
        );
        final summary = _workoutSummary(trackId);
        e.engine.onControl(_startReply(expected: 1, start: trackId));
        e.engine.onData(Uint8List.fromList([0, ...summary]));
        e.engine.onControl(_completion(summary));
        async.elapse(_window);
        e.engine.onControl(_ackReply);
        expect(
          e.logs,
          contains('  request round 2: 0x5 from 2026-06-22T02:20:17.000Z'),
        );
        expect(e.writes.where((w) => w[0] != 0x02), [
          _startBytes(0x05, trackId),
          [0x03, 0x01],
          _startBytes(0x05, trackId.add(const Duration(seconds: 1))),
        ]);
        expect(
          _startInstant(e.writes.last),
          DateTime.utc(2026, 6, 22, 2, 20, 17),
        );

        e.engine.onControl(
          _startReply(
            expected: 0,
            start: trackId.add(const Duration(seconds: 1)),
          ),
        );
        async.flushMicrotasks();
        expect(fetched()?.outcome, TypeFetchOutcome.complete);
      });
    });

    test('0x06 asks for the detail base time plus one second in UTC', () {
      fakeAsync((async) {
        final e = newEngine();
        final base = trackId.add(const Duration(milliseconds: 280));
        _fetch(
          e.engine,
          0x06,
          trackId,
          timeout: const Duration(hours: 1),
        );
        e.engine.onControl(_startReply(expected: 1, start: trackId));
        e.engine.onData(Uint8List.fromList([0, ..._detailBlock(base)]));
        e.engine.onControl(_completion(_detailBlock(base)));
        async.elapse(_window);
        e.engine.onControl(_ackReply);

        expect(
          e.logs,
          contains('  request round 2: 0x6 from 2026-06-22T02:20:17.280Z'),
        );
        expect(
          _startInstant(e.writes.last),
          DateTime.utc(2026, 6, 22, 2, 20, 17),
        );
      });
    });

    test('0x46 keeps the stored track id cursor with no offset shift', () {
      fakeAsync((async) {
        final e = newEngine();
        final cursor = trackId.add(const Duration(seconds: 1));
        final fetched = _capture(_fetch(e.engine, 0x46, cursor));
        e.engine.onControl(_startReply(expected: 1, start: cursor));
        e.engine.onData(
          Uint8List.fromList([0, ..._recoveryBlock(trackId)]),
        );
        e.engine.onControl(_completion(_recoveryBlock(trackId)));
        async.elapse(_window);

        expect(e.writes.where((w) => w[0] == 0x01), [
          _startBytes(0x46, cursor),
        ]);
        expect(
          _startInstant(e.writes.first),
          DateTime.utc(2026, 6, 22, 2, 20, 17),
        );
        expect(fetched()?.outcome, TypeFetchOutcome.complete);
      });
    });

    test('a page anchor carries the reply header as IST wall clock', () {
      fakeAsync((async) {
        final e = newEngine();
        final fetched = _capture(
          _fetch(
            e.engine,
            0x01,
            DateTime.utc(2026, 6, 21, 5, 46),
          ),
        );
        // A 15-byte START reply with the captured header of research/06
        // section 2b.
        e.engine.onControl(
          Uint8List.fromList([
            0x10, 0x01, 0x01, 0x03, 0x00, 0x00, 0x00,
            0xea, 0x07, 0x06, 0x15, 0x0b, 0x10, 0x00, 0x16,
          ]),
        );
        e.engine.onData(Uint8List.fromList([0, ...List.filled(12, 1)]));
        e.engine.onControl(_completion(List.filled(12, 1)));
        async.elapse(_window);
        e.engine.onControl(_ackReply);
        e.engine.onControl(
          _startReply(expected: 0, start: DateTime.utc(2026, 6, 21, 5, 49)),
        );
        async.flushMicrotasks();

        final anchor = fetched()!.roundSegments.single;
        expect(anchor.roundStart, DateTime.utc(2026, 6, 21, 5, 46));
        expect(anchor.toJson(), {
          'byteOffset': 0,
          'roundStart': '2026-06-21T11:16:00',
          'status': 1,
          'size': 3,
          'headerTime': '2026-06-21T05:46:00.000Z',
          'tzQuarterHours': 22,
          'expansionHex': '',
          'compressed': false,
          'wireSize': 12,
        });
      });
    });
  });

  group('per-page zlib decompression', () {
    final since = DateTime(2026, 6, 30, 12);
    List<int> plain(int seed) => [for (var i = 0; i < 12; i++) seed + i];
    List<int> zlib(List<int> b) => ZLibEncoder().convert(b);

    /// One page: START reply [expansion] bytes, then [wire] split in packets.
    ({TypeFetchResult? result, List<List<int>> writes, List<String> logs}) run(
      int code,
      List<({List<int> wire, List<int> expansion})> pages,
    ) {
      final writes = <List<int>>[];
      final logs = <String>[];
      TypeFetchResult? result;
      fakeAsync((async) {
        final engine = TypeSyncEngine(
          (b) async => writes.add(List.of(b)),
          log: logs.add,
        );
        final fetched = _capture(
          _fetch(
            engine,
            code,
            since,
            timeout: const Duration(hours: 1),
          ),
        );
        var start = since;
        for (final page in pages) {
          engine.onControl(
            Uint8List.fromList([
              ..._startReply(expected: 1, start: start),
              ...page.expansion,
            ]),
          );
          for (var i = 0, n = 0; i < page.wire.length; i += 5, n++) {
            final end = i + 5 > page.wire.length ? page.wire.length : i + 5;
            engine.onData(
              Uint8List.fromList([n, ...page.wire.sublist(i, end)]),
            );
          }
          engine.onControl(_completion(page.wire));
          async.elapse(_window);
          engine.onControl(_ackReply);
          start = start.add(const Duration(minutes: 3));
        }
        engine.onControl(_startReply(expected: 0, start: start));
        async.flushMicrotasks();
        result = fetched();
      });
      return (result: result, writes: writes, logs: logs);
    }

    test('compressed pages give the same result as plain pages', () {
      final plainRun = run(0x01, [
        (wire: plain(1), expansion: const []),
        (wire: plain(50), expansion: const []),
      ]);
      final zipped = run(0x01, [
        (wire: zlib(plain(1)), expansion: const [0x01]),
        (wire: zlib(plain(50)), expansion: const [0x01]),
      ]);
      expect(plainRun.result?.outcome, TypeFetchOutcome.complete);
      expect(plainRun.result?.raw, hasLength(24));
      expect(zipped.result?.outcome, plainRun.result?.outcome);
      expect(zipped.result?.raw, plainRun.result?.raw);
      expect(
        zipped.result?.roundSegments.map((a) => (a.byteOffset, a.roundStart)),
        plainRun.result?.roundSegments.map((a) => (a.byteOffset, a.roundStart)),
      );
      expect(zipped.writes, plainRun.writes);
    });

    test('a compressed page logs both sizes', () {
      final wire = zlib(plain(1));
      final r = run(0x0D, [
        (wire: wire, expansion: const [0x01]),
      ]);
      expect(r.logs, contains('  round 1: ${wire.length}B compressed -> 12B'));
    });

    test('a corrupt stream fails the exchange and a good retry succeeds', () {
      final bad = zlib(plain(1))..[0] = 0x00;
      final r = run(0x0D, [
        (wire: bad, expansion: const [0x01]),
        (wire: zlib(plain(1)), expansion: const [0x01]),
      ]);
      final start = [0x01, 0x0D, ...HuamiTime.fromDateTime(since)];
      expect(r.writes.where((w) => w[0] != 0x02).take(3), [
        start,
        [0x03, 0x0D],
        start,
      ]);
      expect(r.logs.any((l) => l.startsWith('  inflate failed')), isTrue);
      expect(r.result?.outcome, TypeFetchOutcome.complete);
      expect(r.result?.raw, plain(1));
    });

    test('a corrupt stream on a no-retry type is badPage with no bytes', () {
      final bad = zlib(plain(1))..[0] = 0x00;
      final r = run(0x05, [
        (wire: bad, expansion: const [0x01]),
      ]);
      expect(r.result?.outcome, TypeFetchOutcome.badPage);
      expect(r.result?.raw, isEmpty);
    });

    test('an absent flag keeps the bytes as received', () {
      final wire = zlib(plain(1));
      final r = run(0x0D, [(wire: wire, expansion: const [])]);
      expect(r.result?.raw, wire);
    });

    test('flag 00 keeps valid zlib bytes as received', () {
      final wire = zlib(plain(1));
      final r = run(0x0D, [
        (wire: wire, expansion: const [0x00]),
      ]);
      expect(r.result?.raw, wire);
    });

    test('an unknown flag keeps the bytes and is logged', () {
      final wire = zlib(plain(1));
      final r = run(0x0D, [
        (wire: wire, expansion: const [0x02]),
      ]);
      expect(r.result?.raw, wire);
      expect(
        r.logs,
        contains('  unknown compression flag 0x2, bytes kept as received'),
      );
    });

    test('a retry decides the flag afresh', () {
      final bad = zlib(plain(1))..[0] = 0x00;
      final good = zlib(plain(1));
      final r = run(0x0D, [
        (wire: bad, expansion: const [0x01]),
        (wire: good, expansion: const []),
      ]);
      expect(r.result?.outcome, TypeFetchOutcome.complete);
      expect(r.result?.raw, good);
    });
  });

  group('completion CRC', () {
    final since = DateTime(2026, 6, 30, 12);
    const wire = [1, 2, 3, 4];

    /// CRC-32 of [wire] (standard polynomial).
    const crc = 0xb63cfbcd;

    Uint8List completion(List<int> extra) =>
        Uint8List.fromList([0x10, 0x02, 0x01, ...extra]);

    ({TypeFetchResult? result, List<String> logs}) run(
      Uint8List reply, {
      int code = 0x0D,
    }) {
      final logs = <String>[];
      final writes = <List<int>>[];
      TypeFetchResult? result;
      fakeAsync((async) {
        final engine = TypeSyncEngine(
          (b) async => writes.add(List.of(b)),
          log: logs.add,
        );
        final fetched = _capture(_fetch(engine, code, since));
        engine.onControl(_startReply(expected: 1, start: since));
        engine.onData(Uint8List.fromList([0, ...wire]));
        engine.onControl(reply);
        async.elapse(_window);
        async.flushMicrotasks();
        result = fetched();
      });
      return (result: result, logs: logs);
    }

    test('a matching CRC logs crc ok', () {
      final r = run(completion([0xcd, 0xfb, 0x3c, 0xb6]));
      expect(r.logs, contains('  crc ok'));
      expect(r.result?.outcome, TypeFetchOutcome.complete);
      expect(r.result?.raw, wire);
    });

    test('a corrupted byte fails the exchange and the retry is accepted', () {
      final writes = <List<int>>[];
      final logs = <String>[];
      TypeFetchResult? result;
      fakeAsync((async) {
        final engine = TypeSyncEngine(
          (b) async => writes.add(List.of(b)),
          log: logs.add,
        );
        final fetched = _capture(_fetch(engine, 0x0D, since));
        engine.onControl(_startReply(expected: 1, start: since));
        engine.onData(Uint8List.fromList([0, ...wire]));
        engine.onControl(completion([0xcc, 0xfb, 0x3c, 0xb6]));
        async.elapse(_window);
        expect(fetched(), isNull);
        expect(
          logs,
          contains(
            '  failed exchange 1 of 3: crc mismatch got=$crc exp=${crc - 1}',
          ),
        );
        expect(writes.last, [0x03, 0x08]);
        engine.onControl(_ackReply);
        expect(writes.last, [0x01, 0x0D, ...HuamiTime.fromDateTime(since)]);
        engine.onControl(_startReply(expected: 1, start: since));
        engine.onData(Uint8List.fromList([0, ...wire]));
        engine.onControl(completion([0xcd, 0xfb, 0x3c, 0xb6]));
        async.elapse(_window);
        result = fetched();
      });
      expect(result?.outcome, TypeFetchOutcome.complete);
      expect(result?.raw, wire);
    });

    test('a 3-byte completion fails the exchange', () {
      final r = run(
        completion([0, 0, 0]),
        code: 0x05,
      );
      expect(
        r.logs,
        contains('  failed exchange 1 of 1: crc absent (3 extra bytes)'),
      );
      expect(r.result?.outcome, TypeFetchOutcome.badPage);
      expect(r.result?.raw, isEmpty);
    });
  });

  group('one exchange at a time', () {
    final since = DateTime(2026, 6, 30, 12);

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

        _fetch(engine, 0x0D, since).then((r) => b = r);
        engine.onControl(Uint8List.fromList([0x10, 0x02, 0x01]));
        engine.onData(Uint8List.fromList([0, 7, 7]));
        async.flushMicrotasks();
        expect(b, isNull);

        engine.onControl(_startReply(expected: 1, start: since));
        engine.onData(Uint8List.fromList([0, 1, 2, 3]));
        engine.onControl(_completion([1, 2, 3]));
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
        expect(
          writes.where((w) => w.length == 1 && w[0] == 0x02),
          hasLength(1),
        );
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

    test(
      'a lost link fails every later fetch at once without writing',
      () async {
        final writes = <List<int>>[];
        final engine = TypeSyncEngine((b) async => writes.add(List.of(b)));
        engine.abortDisconnected();
        final result = await _fetch(engine, 0x01, since);
        expect(result.outcome, TypeFetchOutcome.disconnected);
        expect(writes, isEmpty);
      },
    );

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
            0x16,
          ]),
        );

        final result = await fetched;
        expect(result.raw, isEmpty);
        expect(result.expected, 0);
        expect(result.roundStart, isNull);
        expect(writes, [
          [0x01, code, ...HuamiTime.fromDateTime(since)],
          [0x03, 0x01],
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
      engine.onControl(_completion(_detailBlock(finalBlock)));
      async.elapse(_window);
      engine.onControl(_ackReply);

      expect(writes.last, [
        0x01,
        0x06,
        ...HuamiTime.fromDateTime(finalBlock.add(const Duration(seconds: 1))),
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
          ByteData.sublistView(bytes).setUint32(
            1,
            timestamp.millisecondsSinceEpoch ~/ 1000,
            Endian.little,
          );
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
          ),
        );
        engine.onControl(firstReply);
        engine.onData(Uint8List.fromList([0, ...first]));
        engine.onControl(_completion(first));
        async.elapse(_window);
        engine.onControl(_ackReply);
        expect(writes.last, [
          1,
          0x25,
          ...HuamiTime.fromDateTime(
            firstTime.add(const Duration(seconds: 30)),
          ),
        ]);
        engine.onControl(secondReply);
        engine.onData(Uint8List.fromList([0, ...second]));
        engine.onControl(_completion(second));
        async.elapse(_window);
        engine.onControl(_ackReply);
        engine.onControl(
          _startReply(
            expected: 0,
            start: secondTime.add(const Duration(minutes: 1)),
          ),
        );
        async.flushMicrotasks();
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

  group('single exchange', () {
    final base = DateTime.utc(2026, 6, 30, 12);

    test('accepts one page and closes without a second round', () {
      fakeAsync((async) {
        final writes = <List<int>>[];
        final engine = TypeSyncEngine((b) async => writes.add(List.of(b)));
        final fetched = _capture(
          _fetch(engine, 0x05, base, singleExchange: true),
        );
        engine.onControl(_startReply(expected: 1, start: base));
        engine.onData(Uint8List.fromList([0, 1, 2, 3]));
        engine.onControl(_completion([1, 2, 3]));
        async.elapse(_window);
        async.flushMicrotasks();

        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, [1, 2, 3]);
        expect(result.roundStart, isNotNull);
        expect(writes.where((w) => w.first == 0x01), hasLength(1));
        expect(writes.where((w) => w.first == 0x02), hasLength(1));
      });
    });

    test('a failed page ends the exchange without a retry', () {
      fakeAsync((async) {
        final writes = <List<int>>[];
        final engine = TypeSyncEngine((b) async => writes.add(List.of(b)));
        final fetched = _capture(
          _fetch(engine, 0x06, base, singleExchange: true),
        );
        engine.onControl(_startReply(expected: 1, start: base));
        engine.onData(Uint8List.fromList([0, 1, 2, 3]));
        engine.onControl(Uint8List.fromList([0x10, 0x02, 0x02]));
        async.elapse(_window);
        async.flushMicrotasks();

        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.badPage);
        expect(result.raw, isEmpty);
        expect(writes.where((w) => w.first == 0x01), hasLength(1));
      });
    });
  });
  group('next START by type', () {

    ({TypeSyncEngine engine, List<List<int>> writes}) newEngine() {
      final writes = <List<int>>[];
      return (
        engine: TypeSyncEngine((b) async => writes.add(List.of(b))),
        writes: writes,
      );
    }

    test('0x3A asks for the last timestamp plus one second', () {
      fakeAsync((async) {
        final e = newEngine();
        final since = DateTime.utc(2026, 6, 20);
        final last = DateTime.utc(2026, 6, 22);
        final fetched = _capture(_fetch(e.engine, 0x3A, since));
        e.engine.onControl(_startReply(expected: 1, start: since));
        final payload = _epochPayload([since, last], 6);
        e.engine.onData(Uint8List.fromList([0, ...payload]));
        e.engine.onControl(_completion(payload));
        async.elapse(_window);
        e.engine.onControl(_ackReply);

        expect(e.writes.where((w) => w[0] == 0x01), hasLength(2));
        expect(
          _startInstant(e.writes.last),
          last.add(const Duration(seconds: 1)),
        );

        e.engine.onControl(
          _startReply(
            expected: 0,
            start: last.add(const Duration(seconds: 1)),
          ),
        );
        async.flushMicrotasks();
        expect(fetched()!.outcome, TypeFetchOutcome.complete);
      });
    });

    test('0x25 asks for the last timestamp plus thirty seconds', () {
      fakeAsync((async) {
        final e = newEngine();
        final since = DateTime.utc(2026, 6, 20);
        final last = DateTime.utc(2026, 6, 20, 0, 7);
        final fetched = _capture(_fetch(e.engine, 0x25, since));
        e.engine.onControl(_startReply(expected: 1, start: since));
        final payload = _epochPayload([last], 65, header: 0x02);
        e.engine.onData(Uint8List.fromList([0, ...payload]));
        e.engine.onControl(_completion(payload));
        async.elapse(_window);
        e.engine.onControl(_ackReply);

        expect(e.writes.where((w) => w[0] == 0x01), hasLength(2));
        expect(
          _startInstant(e.writes.last),
          last.add(const Duration(seconds: 30)),
        );

        e.engine.onControl(
          _startReply(
            expected: 0,
            start: last.add(const Duration(seconds: 30)),
          ),
        );
        async.flushMicrotasks();
        expect(fetched()!.outcome, TypeFetchOutcome.complete);
      });
    });

    test('0x48 asks for the last timestamp plus sixty seconds', () {
      fakeAsync((async) {
        final e = newEngine();
        final since = DateTime.utc(2026, 6, 20);
        final last = DateTime.utc(2026, 6, 20, 3, 12);
        final fetched = _capture(_fetch(e.engine, 0x48, since));
        e.engine.onControl(_startReply(expected: 1, start: since));
        final payload = _epochPayload([last], 594);
        e.engine.onData(Uint8List.fromList([0, ...payload]));
        e.engine.onControl(_completion(payload));
        async.elapse(_window);
        e.engine.onControl(_ackReply);

        expect(e.writes.where((w) => w[0] == 0x01), hasLength(2));
        expect(
          _startInstant(e.writes.last),
          last.add(const Duration(minutes: 1)),
        );

        e.engine.onControl(
          _startReply(expected: 0, start: last.add(const Duration(minutes: 1))),
        );
        async.flushMicrotasks();
        expect(fetched()!.outcome, TypeFetchOutcome.complete);
      });
    });

    test('0x01 asks for the header plus N minutes with no extra second', () {
      fakeAsync((async) {
        final e = newEngine();
        final since = DateTime.utc(2026, 6, 21, 5, 46);
        final fetched = _capture(_fetch(e.engine, 0x01, since));
        e.engine.onControl(_startReply(expected: 1, start: since));
        e.engine.onData(Uint8List.fromList([0, ...List.filled(12, 1)]));
        e.engine.onControl(_completion(List.filled(12, 1)));
        async.elapse(_window);
        e.engine.onControl(_ackReply);

        expect(e.writes.where((w) => w[0] == 0x01), hasLength(2));
        expect(
          _startInstant(e.writes.last),
          since.add(const Duration(minutes: 3)),
        );

        e.engine.onControl(
          _startReply(expected: 0, start: since.add(const Duration(minutes: 3))),
        );
        async.flushMicrotasks();
        expect(fetched()!.outcome, TypeFetchOutcome.complete);
      });
    });

    test('0x13 asks for the header plus N minutes plus one second', () {
      fakeAsync((async) {
        final e = newEngine();
        final since = DateTime.utc(2026, 6, 21, 5, 46);
        final fetched = _capture(_fetch(e.engine, 0x13, since));
        e.engine.onControl(_startReply(expected: 1, start: since));
        e.engine.onData(Uint8List.fromList([0, 1, 1, 1]));
        e.engine.onControl(_completion([1, 1, 1]));
        async.elapse(_window);
        e.engine.onControl(_ackReply);

        expect(e.writes.where((w) => w[0] == 0x01), hasLength(2));
        expect(
          _startInstant(e.writes.last),
          since.add(const Duration(minutes: 3, seconds: 1)),
        );

        e.engine.onControl(
          _startReply(
            expected: 0,
            start: since.add(const Duration(minutes: 3, seconds: 1)),
          ),
        );
        async.flushMicrotasks();
        expect(fetched()!.outcome, TypeFetchOutcome.complete);
      });
    });

    test('0x58 asks for the header plus N minutes plus one second', () {
      fakeAsync((async) {
        final e = newEngine();
        final since = DateTime.utc(2026, 12, 12, 6);
        final fetched = _capture(_fetch(e.engine, 0x58, since));
        e.engine.onControl(_startReply(expected: 3, start: since));
        final payload = List.generate(36, (i) => i % 7 + 1);
        e.engine.onData(Uint8List.fromList([0, ...payload]));
        e.engine.onControl(_completion(payload));
        async.elapse(_window);
        e.engine.onControl(_ackReply);

        expect(e.writes.where((w) => w[0] == 0x01), hasLength(2));
        expect(
          _startInstant(e.writes.last),
          since.add(const Duration(minutes: 3, seconds: 1)),
        );

        e.engine.onControl(
          _startReply(
            expected: 0,
            start: since.add(const Duration(minutes: 3, seconds: 1)),
          ),
        );
        async.flushMicrotasks();
        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, hasLength(36));
        expect(result.roundSegments.first.roundStart, since);
      });
    });

    test('0x12 accepts one START and does not page', () {
      fakeAsync((async) {
        final e = newEngine();
        final since = DateTime.utc(2026, 6, 21, 5, 46);
        final fetched = _capture(_fetch(e.engine, 0x12, since));
        e.engine.onControl(_startReply(expected: 1, start: since));
        e.engine.onData(Uint8List.fromList([0, 1, 2, 3, 4]));
        e.engine.onControl(_completion([1, 2, 3, 4]));
        async.elapse(_window);
        async.flushMicrotasks();

        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, [1, 2, 3, 4]);
        expect(e.writes.where((w) => w[0] == 0x01), hasLength(1));
      });
    });

    test('0x07 accepts one START and keeps the requested cursor', () {
      fakeAsync((async) {
        final e = newEngine();
        final since = DateTime.utc(2026, 7, 1, 11, 16, 42);
        final fetched = _capture(_fetch(e.engine, 0x07, since));
        e.engine.onControl(_startReply(expected: 1, start: since));
        e.engine.onData(Uint8List.fromList([0, 1, 2, 3]));
        e.engine.onControl(_completion([1, 2, 3]));
        async.elapse(_window);
        async.flushMicrotasks();

        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(e.writes.where((w) => w[0] == 0x01), hasLength(1));
        expect(_startInstant(e.writes.first), since);
        // The result reports no separate cursor; its only reported time is
        // the round start, which stays at the requested START.
        expect(result.roundStart, since);
      });
    });
  });

  group('START size check', () {
    final since = DateTime.utc(2026, 6, 30, 12);

    test('a payload equal to the START size is accepted', () {
      fakeAsync((async) {
        final engine = TypeSyncEngine((_) async {});
        final fetched = _capture(_fetch(engine, 0x0D, since));
        engine.onControl(_startReply(expected: 6, start: since));
        engine.onData(Uint8List.fromList([0, ...List.filled(6, 1)]));
        engine.onControl(_completion(List.filled(6, 1)));
        async.elapse(_window);
        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, hasLength(6));
      });
    });

    test('a payload that is a multiple of the START size is accepted', () {
      fakeAsync((async) {
        final engine = TypeSyncEngine((_) async {});
        final fetched = _capture(_fetch(engine, 0x0D, since));
        engine.onControl(_startReply(expected: 6, start: since));
        engine.onData(Uint8List.fromList([0, ...List.filled(12, 1)]));
        engine.onControl(_completion(List.filled(12, 1)));
        async.elapse(_window);
        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, hasLength(12));
      });
    });

    test('a short page is badPage and keeps the pages before it', () {
      fakeAsync((async) {
        final logs = <String>[];
        final engine = TypeSyncEngine((_) async {}, log: logs.add);
        final last = since.add(const Duration(minutes: 2));
        final fetched = _capture(
          _fetch(engine, 0x3A, since, timeout: const Duration(hours: 1)),
        );
        final firstPage = _epochPayload([since, last], 6);
        engine.onControl(_startReply(expected: 6, start: since));
        engine.onData(Uint8List.fromList([0, ...firstPage]));
        engine.onControl(_completion(firstPage));
        async.elapse(_window);
        engine.onControl(_ackReply);

        engine.onControl(
          _startReply(
            expected: 6,
            start: last.add(const Duration(seconds: 1)),
          ),
        );
        engine.onData(Uint8List.fromList([0, 1, 2, 3, 4]));
        engine.onControl(_completion([1, 2, 3, 4]));
        async.elapse(_window);

        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.badPage);
        expect(result.raw, _epochPayload([since, last], 6));
        expect(result.roundSegments, hasLength(1));
        expect(logs, contains('  bad page: payload 4 below START size 6'));
      });
    });

    test('a payload the START size does not divide is badPage', () {
      fakeAsync((async) {
        final logs = <String>[];
        final writes = <List<int>>[];
        final engine = TypeSyncEngine(
          (b) async => writes.add(List.of(b)),
          log: logs.add,
        );
        final fetched = _capture(_fetch(engine, 0x46, since));
        engine.onControl(_startReply(expected: 4, start: since));
        engine.onData(Uint8List.fromList([0, ...List.filled(6, 1)]));
        engine.onControl(_completion(List.filled(6, 1)));
        async.elapse(_window);
        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.badPage);
        expect(result.raw, isEmpty);
        expect(
          logs,
          contains(
            '  bad page: START size 4 does not divide payload 6',
          ),
        );
        expect(writes.last, [0x03, 0x0E]);
      });
    });

    test('0x01 counts records, not bytes', () {
      fakeAsync((async) {
        final engine = TypeSyncEngine((_) async {});
        final fetched = _capture(_fetch(engine, 0x01, since));
        engine.onControl(_startReply(expected: 2, start: since));
        engine.onData(Uint8List.fromList([0, ...List.filled(16, 1)]));
        engine.onControl(_completion(List.filled(16, 1)));
        async.elapse(_window);
        engine.onControl(_ackReply);

        engine.onControl(
          _startReply(
            expected: 0,
            start: since.add(const Duration(minutes: 2)),
          ),
        );
        async.flushMicrotasks();
        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, hasLength(16));
      });
    });

    test('an exempt type may be smaller than the START size', () {
      fakeAsync((async) {
        final engine = TypeSyncEngine((_) async {});
        final fetched = _capture(_fetch(engine, 0x50, since));
        engine.onControl(_startReply(expected: 10, start: since));
        engine.onData(Uint8List.fromList([0, 1, 2, 3, 4]));
        engine.onControl(_completion([1, 2, 3, 4]));
        async.elapse(_window);
        final result = fetched()!;
        expect(result.outcome, TypeFetchOutcome.complete);
        expect(result.raw, [1, 2, 3, 4]);
      });
    });
  });
}

const _window = Duration(milliseconds: 300);

/// Accepted bytes of [packets]: every packet's payload after its counter.
List<int> _wire(List<Uint8List> packets) => [
  for (final packet in packets) ...packet.sublist(1),
];

/// The strap's reply to ACK 03 09.
final _ackReply = Uint8List.fromList([0x10, 0x03, 0x01]);

/// A completion reply `10 02 01` carrying the CRC32 LE of [wire], the page's
/// accepted bytes.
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
  Duration timeout = const Duration(seconds: 30),
  bool singleExchange = false,
}) => engine.fetchType(
  code,
  since,
  timeout: timeout,
  singleExchange: singleExchange,
);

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

List<int> _startBytes(int code, DateTime at) => [
  0x01,
  code,
  ...HuamiTime.fromDateTime(at),
];

/// Instant a written START asks for: its wall clock minus its tz byte.
DateTime _startInstant(List<int> write) {
  final d = Uint8List.fromList(write);
  final year = ByteData.sublistView(d, 2, 4).getUint16(0, Endian.little);
  final wall = DateTime.utc(year, d[4], d[5], d[6], d[7], d[8]);
  return wall.subtract(Duration(minutes: d[9].toSigned(8) * 15));
}

/// [times] as epoch-stamped records of [stride] bytes, with an optional
/// opening [header] byte.
List<int> _epochPayload(
  List<DateTime> times,
  int stride, {
  int? header,
}) => [
  if (header != null) header,
  for (final time in times) ...[
    for (var index = 0; index < 4; index++)
      ((time.millisecondsSinceEpoch ~/ 1000) >> (8 * index)) & 0xff,
    ...List.filled(stride - 4, 0),
  ],
];

/// One 0x05 protobuf summary whose field 2.1 start is [start].
List<int> _workoutSummary(DateTime start) {
  final sec = start.millisecondsSinceEpoch ~/ 1000;
  final meta = [0x08, ..._varint(sec), 0x18, 92];
  final duration = [0x08, ..._varint(5400)];
  return [
    0x0a, 0x03, 0x32, 0x2e, 0x31,
    0x12, meta.length, ...meta,
    0x3a, duration.length, ...duration,
  ];
}

/// One 0x46 block: track id u32, count u32, then the bpm bytes.
List<int> _recoveryBlock(DateTime trackId) {
  final sec = trackId.millisecondsSinceEpoch ~/ 1000;
  return [
    for (var index = 0; index < 4; index++) (sec >> (8 * index)) & 0xff,
    0x03, 0x00, 0x00, 0x00,
    0x41, 0x50, 0x5b,
  ];
}

List<int> _varint(int value) {
  final out = <int>[];
  var rest = value;
  while (rest > 0x7f) {
    out.add((rest & 0x7f) | 0x80);
    rest >>= 7;
  }
  out.add(rest);
  return out;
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
