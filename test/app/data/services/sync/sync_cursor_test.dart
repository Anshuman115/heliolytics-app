import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/core/errors/protocol_exception.dart';
import 'package:heliolytics/app/data/models/sync_coverage.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/services/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/app/data/services/sync/dump_status.dart';
import 'package:heliolytics/app/data/services/sync/sync_fetcher.dart';
import 'package:heliolytics/app/data/services/sync/sync_window.dart';
import 'package:heliolytics/app/data/services/sync/sync_window_plan.dart';

import 'sync_fetcher_test.dart' show FakeBand;

const Object _absent = Object();

void main() {
  final now = DateTime.utc(2026, 7, 26, 12);
  const overlap = Duration(minutes: syncCoverageOverlapMinutes);
  final mark = DateTime.utc(2026, 7, 26, 9, 30, 42);

  /// [rows] by part key, split as the server sends them: measured types
  /// (except 0x46) in `types`, everything else in `cursors`.
  SyncCoverage coverage(Map<String, DateTime?> rows) {
    bool inTypes(String key) =>
        SyncCoverage.measuredTypeCodes.contains(key) &&
        key != SyncCoverage.cursorOnlyMeasuredCode;
    return SyncCoverage(
      hasData: true,
      dataThrough: now,
      types: {
        for (final code in SyncCoverage.measuredTypeCodes) code: null,
        for (final e in rows.entries)
          if (inTypes(e.key)) e.key: e.value,
      },
      cursors: {
        for (final e in rows.entries)
          if (!inTypes(e.key) && e.value != null) e.key: e.value!,
      },
    );
  }

  group('plan', () {
    test(
      'a raw-only type with a coverage row starts from it less the overlap',
      () {
        final plan = SyncWindow.plan(
          coverage: coverage({'0x26': mark}),
          now: now,
        );

        expect(SyncWindow.sinceForType(plan, '0x26'), mark.subtract(overlap));
      },
    );

    test('a raw-only type with no row takes the first-sync floor, not the '
        'server watermark', () {
      final plan = SyncWindow.plan(coverage: coverage({}), now: now);

      expect(SyncWindow.sinceForType(plan, '0x26'), historyStart);
    });

    test(
      'a channel job resumes from its own row, another job from the floor',
      () {
        final plan = SyncWindow.plan(
          coverage: coverage({'ch0001_08': mark}),
          jobParts: const ['ch0001_08', 'ch0001_0c'],
          now: now,
        );

        expect(
          SyncWindow.sinceForJob(plan, 'ch0001_08'),
          mark.subtract(overlap),
        );
        expect(SyncWindow.sinceForJob(plan, 'ch0001_0c'), historyStart);
      },
    );

    test('unreadable coverage backfills jobs with the 20-day window', () {
      final plan = SyncWindow.plan(jobParts: const ['ch0001_08'], now: now);

      expect(
        SyncWindow.sinceForJob(plan, 'ch0001_08'),
        now.subtract(const Duration(days: initialSyncBackfillDays)),
      );
    });
  });

  group('coverage model', () {
    Map<String, dynamic> json({Object? cursors = _absent}) => {
      'hasData': true,
      'types': <String, Object?>{
        for (final code in SyncCoverage.measuredTypeCodes) code: null,
      },
      if (!identical(cursors, _absent)) 'cursors': cursors,
    };

    test('parses cursors of raw-only types, 0x46 and channel jobs', () {
      final parsed = SyncCoverage.fromJson(
        json(
          cursors: {
            '0x26': '2026-07-26T09:30:42Z',
            '0x46': '2026-07-26T10:00:00Z',
            'ch0001_08': '2026-07-26T10:00:00+05:30',
          },
        ),
      );

      expect(parsed.cursors['0x26'], mark);
      expect(parsed.cursors['0x46'], DateTime.utc(2026, 7, 26, 10));
      expect(parsed.cursors['ch0001_08'], DateTime.utc(2026, 7, 26, 4, 30));
      expect(parsed.types.keys, unorderedEquals(SyncCoverage.measuredTypeCodes));
      expect(parsed.types['0x46'], isNull);
    });

    test('cursors may be absent or empty', () {
      expect(SyncCoverage.fromJson(json()).cursors, isEmpty);
      expect(SyncCoverage.fromJson(json(cursors: <String, dynamic>{})).cursors, isEmpty);
    });

    test('an unknown key in types is ignored', () {
      final body = json();
      (body['types'] as Map<String, Object?>)['0xEE'] = 'not even a time';

      final parsed = SyncCoverage.fromJson(body);

      expect(parsed.types.containsKey('0xEE'), isFalse);
    });

    test('a malformed cursor value is a protocol error', () {
      for (final bad in <Object?>[
        'yesterday',
        '2026-07-26',
        '2026-07-26T09:30:42',
        42,
        null,
      ]) {
        expect(
          () => SyncCoverage.fromJson(json(cursors: {'0x26': bad})),
          throwsA(isA<ProtocolException>()),
          reason: '$bad',
        );
      }
      expect(
        () => SyncCoverage.fromJson(json(cursors: ['0x26'])),
        throwsA(isA<ProtocolException>()),
      );
    });

    test('a malformed mark in types is a protocol error', () {
      final body = json();
      (body['types'] as Map<String, Object?>)['0x01'] = 'soon';

      expect(
        () => SyncCoverage.fromJson(body),
        throwsA(isA<ProtocolException>()),
      );
    });
  });

  group('cursors drive the plan', () {
    test('0x46 resumes from its cursor while types.0x46 is null', () {
      final cov = SyncCoverage(
        hasData: true,
        types: {for (final c in SyncCoverage.measuredTypeCodes) c: null},
        cursors: {'0x46': mark},
      );

      final plan = SyncWindow.plan(coverage: cov, now: now);

      expect(cov.types['0x46'], isNull);
      expect(SyncWindow.sinceForType(plan, '0x46'), mark.subtract(overlap));
    });

    test('a raw-only type and a channel job resume from cursors', () {
      final cov = SyncCoverage(
        hasData: true,
        types: {for (final c in SyncCoverage.measuredTypeCodes) c: null},
        cursors: {'0x26': mark, 'ch0049_08': mark},
      );

      final plan = SyncWindow.plan(
        coverage: cov,
        jobParts: const ['ch0049_08', 'ch0049_0c'],
        now: now,
      );

      expect(SyncWindow.sinceForType(plan, '0x26'), mark.subtract(overlap));
      expect(SyncWindow.sinceForJob(plan, 'ch0049_08'), mark.subtract(overlap));
      expect(SyncWindow.sinceForJob(plan, 'ch0049_0c'), historyStart);
    });

    test('a measured type ignores a cursor of the same key', () {
      final other = mark.add(const Duration(hours: 1));
      final cov = SyncCoverage(
        hasData: true,
        types: {
          for (final c in SyncCoverage.measuredTypeCodes) c: null,
          '0x01': mark,
        },
        cursors: {'0x01': other},
      );

      final plan = SyncWindow.plan(coverage: cov, now: now);

      expect(SyncWindow.sinceForType(plan, '0x01'), mark.subtract(overlap));
    });

    test('a malformed cursor fails the read, so the plan backfills 20 days', () {
      final read = () {
        try {
          return SyncCoverage.fromJson({
            'hasData': true,
            'types': {
              for (final c in SyncCoverage.measuredTypeCodes) c: null,
            },
            'cursors': {'0x26': 'soon'},
          });
        } on ProtocolException {
          return null;
        }
      }();

      final plan = SyncWindow.plan(coverage: read, now: now);

      expect(read, isNull);
      expect(
        SyncWindow.sinceForType(plan, '0x26'),
        now.subtract(const Duration(days: initialSyncBackfillDays)),
      );
    });
  });

  group('catalog cursor', () {
    final since = DateTime.utc(2026, 7, 26);
    final plan = SyncWindowPlan(
      perTypeSince: {for (final code in productionFetchTypeCodes) code: since},
      logLines: const [],
    );
    final page = [
      SyncPageAnchor(byteOffset: 0, roundStart: DateTime.utc(2026, 7, 26, 8)),
    ];
    // Header 0x02, then one 30-byte record stamped 2026-07-26T08:00:10Z.
    final epoch =
        DateTime.utc(2026, 7, 26, 8, 0, 10).millisecondsSinceEpoch ~/ 1000;
    final raw26 = [
      0x02,
      epoch & 0xff,
      (epoch >> 8) & 0xff,
      (epoch >> 16) & 0xff,
      (epoch >> 24) & 0xff,
      ...List.filled(26, 0),
    ];

    test('a complete raw-only transfer sends the next START', () async {
      final payload = await fetchSession(
        client: FakeBand(bytesByCode: {0x26: raw26}, segments: page),
        deviceMac: null,
        plan: plan,
      );
      final e = payload.catalog.chunked.firstWhere((e) => e.code == '0x26');

      expect(e.cursor, DateTime.utc(2026, 7, 26, 8, 0, 40));
      expect(e.toJson()['cursor'], '2026-07-26T08:00:40.000Z');
    });

    test(
      'a per-minute type sends the last page start plus its minutes',
      () async {
        final payload = await fetchSession(
          client: FakeBand(
            bytesByCode: {0x01: List.filled(12, 1)},
            segments: page,
          ),
          deviceMac: null,
          plan: plan,
        );
        final e = payload.catalog.chunked.firstWhere((e) => e.code == '0x01');

        // 3 records from 08:00: last 08:02, next START +1 min.
        expect(e.cursor, DateTime.utc(2026, 7, 26, 8, 3));
      },
    );

    test('a failed or incomplete transfer sends no cursor', () async {
      final payload = await fetchSession(
        client: FakeBand(
          bytesByCode: {0x26: raw26},
          segments: page,
          outcomeByCode: {0x26: TypeFetchOutcome.badPage},
        ),
        deviceMac: null,
        plan: plan,
      );
      final e = payload.catalog.chunked.firstWhere((e) => e.code == '0x26');

      expect(e.status, DumpStatus.ok);
      expect(e.cursor, isNull);
      expect(e.toJson().containsKey('cursor'), isFalse);
    });

    test('an empty complete transfer sends no cursor', () async {
      final payload = await fetchSession(
        client: FakeBand(),
        deviceMac: null,
        plan: plan,
      );

      // The fake serves a real workout pair, which legitimately has one.
      expect(
        payload.catalog.chunked
            .where((e) => !{'0x05', '0x06', '0x2C'}.contains(e.code))
            .every((e) => e.cursor == null),
        isTrue,
      );
    });
  });

  group('per-second heart rate cursors', () {
    final t0 = DateTime.utc(2026, 7, 26, 8);
    List<int> u32(DateTime t) {
      final s = t.millisecondsSinceEpoch ~/ 1000;
      return [for (var i = 0; i < 4; i++) (s >> (8 * i)) & 0xff];
    }

    final anchors = [SyncPageAnchor(byteOffset: 0, roundStart: t0)];

    test('0x57: last real sample after 0xFF trim, plus 1 s', () {
      final raw = Uint8List.fromList([
        ...u32(t0),
        4,
        0,
        60,
        61,
        0xff,
        0xff,
        ...u32(t0.add(const Duration(minutes: 5))),
        2,
        0,
        0xff,
        0xff,
      ]);

      expect(
        nextCursorFor(strapRecordType(0x57)!, raw, anchors, now),
        t0.add(const Duration(seconds: 2)),
      );
    });

    test('0x57: a later page is read from its own anchor offset', () {
      final first = [...u32(t0), 1, 0, 60];
      final second = [...u32(t0.add(const Duration(hours: 1))), 2, 0, 70, 71];
      final raw = Uint8List.fromList([...first, ...second]);

      expect(
        nextCursorFor(strapRecordType(0x57)!, raw, [
          anchors.single,
          SyncPageAnchor(
            byteOffset: first.length,
            roundStart: t0.add(const Duration(hours: 1)),
          ),
        ], now),
        t0.add(const Duration(hours: 1, seconds: 2)),
      );
    });

    for (final code in [0x4C, 0x55]) {
      test('0x${code.toRadixString(16)}: last record ts plus 1 s', () {
        final raw = Uint8List.fromList([
          ...u32(t0),
          60,
          ...u32(t0.add(const Duration(seconds: 9))),
          61,
        ]);

        expect(
          nextCursorFor(strapRecordType(code)!, raw, anchors, now),
          t0.add(const Duration(seconds: 10)),
        );
      });
    }

    test(
      'a complete 0x57 transfer puts the cursor on its catalog entry',
      () async {
        final raw = [...u32(t0), 2, 0, 60, 61];
        final payload = await fetchSession(
          client: FakeBand(bytesByCode: {0x57: raw}, segments: anchors),
          deviceMac: null,
          plan: SyncWindowPlan(
            perTypeSince: {
              for (final code in productionFetchTypeCodes) code: t0,
            },
            logLines: const [],
          ),
        );
        final e = payload.catalog.chunked.firstWhere((e) => e.code == '0x57');

        expect(e.file, '0x57_raw.bin');
        expect(e.cursor, t0.add(const Duration(seconds: 2)));
        expect(payload.rawByCode['0x57'], raw);
      },
    );

    test('each type resumes from its own coverage row, less the overlap', () {
      final rows = {
        '0x4C': DateTime.utc(2026, 7, 26, 9),
        '0x57': DateTime.utc(2026, 7, 26, 10),
        '0x55': DateTime.utc(2026, 7, 26, 11),
      };
      final plan = SyncWindow.plan(coverage: coverage(rows), now: now);

      for (final e in rows.entries) {
        expect(SyncWindow.sinceForType(plan, e.key), e.value.subtract(overlap));
      }
    });
  });

  group('daily types start at local midnight (ticket 116)', () {
    DateTime midnightOf(DateTime t) {
      final l = t.toLocal();
      return DateTime(l.year, l.month, l.day);
    }

    final rowA = DateTime.utc(2026, 7, 26, 9, 30, 42);
    final row01 = DateTime.utc(2026, 7, 25, 22, 15);

    test('0x3A starts at local midnight of its own row', () {
      final plan = SyncWindow.plan(
        coverage: coverage({'0x3A': rowA}),
        now: now,
      );

      expect(SyncWindow.sinceForType(plan, '0x3A'), midnightOf(rowA));
    });

    test('0x3D without a row takes local midnight of the 0x01 row', () {
      final plan = SyncWindow.plan(
        coverage: coverage({'0x01': row01}),
        now: now,
      );

      expect(SyncWindow.sinceForType(plan, '0x3D'), midnightOf(row01));
    });

    test('0x3D with its own row ignores the 0x01 row', () {
      final plan = SyncWindow.plan(
        coverage: coverage({'0x01': row01, '0x3D': rowA}),
        now: now,
      );

      expect(SyncWindow.sinceForType(plan, '0x3D'), midnightOf(rowA));
    });

    test('no row anywhere is the first-sync floor', () {
      final plan = SyncWindow.plan(coverage: coverage({}), now: now);

      expect(SyncWindow.sinceForType(plan, '0x3A'), historyStart);
      expect(SyncWindow.sinceForType(plan, '0x3D'), historyStart);
      expect(SyncWindow.sinceForType(plan, '0x4E'), historyStart);
    });

    test('0x4E resumes from its row less the overlap', () {
      final plan = SyncWindow.plan(
        coverage: coverage({'0x4E': rowA}),
        now: now,
      );

      expect(SyncWindow.sinceForType(plan, '0x4E'), rowA.subtract(overlap));
    });

    test('cursors: 0x3A, 0x3D last ts + 1 s, 0x4E last ts + 60 s', () {
      final t = DateTime.utc(2026, 7, 26, 8);
      final sec = t.millisecondsSinceEpoch ~/ 1000;
      final ts = [for (var i = 0; i < 4; i++) (sec >> (8 * i)) & 0xff];
      final anchors = [SyncPageAnchor(byteOffset: 0, roundStart: t)];
      Uint8List rec(int size) =>
          Uint8List.fromList([...ts, ...List.filled(size - 4, 1)]);

      expect(
        nextCursorFor(strapRecordType(0x3A)!, rec(6), anchors, now),
        t.add(const Duration(seconds: 1)),
      );
      expect(
        nextCursorFor(strapRecordType(0x3D)!, rec(6), anchors, now),
        t.add(const Duration(seconds: 1)),
      );
      expect(
        nextCursorFor(strapRecordType(0x4E)!, rec(9), anchors, now),
        t.add(const Duration(minutes: 1)),
      );
    });
  });

  group('sleep oxygen first STARTs (ticket 117)', () {
    final row = DateTime.utc(2026, 7, 26, 9, 30, 42);

    test('0x4A starts 1 s before its row, 0x27 1 s after, no overlap', () {
      final plan = SyncWindow.plan(
        coverage: coverage({'0x4A': row, '0x27': row}),
        now: now,
      );

      expect(
        SyncWindow.sinceForType(plan, '0x4A'),
        row.subtract(const Duration(seconds: 1)),
      );
      expect(
        SyncWindow.sinceForType(plan, '0x27'),
        row.add(const Duration(seconds: 1)),
      );
    });

    test('no row is the first-sync floor', () {
      final plan = SyncWindow.plan(coverage: coverage({}), now: now);

      expect(SyncWindow.sinceForType(plan, '0x4A'), historyStart);
      expect(SyncWindow.sinceForType(plan, '0x27'), historyStart);
    });

    test('cursors: 0x4A belongTime + 60 s; 0x27 ts + 30 s with or without a '
        'version byte', () {
      final t = DateTime.utc(2026, 7, 26, 8);
      final sec = t.millisecondsSinceEpoch ~/ 1000;
      final ts = [for (var i = 0; i < 4; i++) (sec >> (8 * i)) & 0xff];
      final anchors = [SyncPageAnchor(byteOffset: 0, roundStart: t)];
      List<int> rec(int size) => [...ts, ...List.filled(size - 4, 1)];

      expect(
        nextCursorFor(
          strapRecordType(0x4A)!,
          Uint8List.fromList(rec(2896)),
          anchors,
          now,
        ),
        t.add(const Duration(minutes: 1)),
      );
      for (final raw in [
        rec(485),
        [0x02, ...rec(485)],
      ]) {
        expect(
          nextCursorFor(
            strapRecordType(0x27)!,
            Uint8List.fromList(raw),
            anchors,
            now,
          ),
          t.add(const Duration(seconds: 30)),
        );
      }
    });
  });

  group('workout effect 0x3B (ticket 118)', () {
    final clock = DateTime.utc(2026, 7, 26, 12);
    SyncWindowPlan planAt(DateTime? row) =>
        SyncWindow.plan(coverage: coverage({'0x3B': row}), now: clock);

    test('starts at the stored cursor when it is older than 12 hours', () {
      final row = DateTime.utc(2026, 7, 20, 8);

      expect(SyncWindow.sinceForType(planAt(row), '0x3B'), row);
    });

    test('a cursor inside the last 12 hours is floored to now - 12 h', () {
      final row = DateTime.utc(2026, 7, 26, 9);

      expect(
        SyncWindow.sinceForType(planAt(row), '0x3B'),
        clock.subtract(const Duration(hours: 12)),
      );
    });

    test('a cursor more than an hour ahead is repaired 48 hours back', () {
      final row = DateTime.utc(2026, 7, 28);

      expect(
        SyncWindow.sinceForType(planAt(row), '0x3B'),
        clock.subtract(const Duration(hours: 48)),
      );
    });

    test('no row is the first-sync floor', () {
      expect(SyncWindow.sinceForType(planAt(null), '0x3B'), historyStart);
    });

    final header = DateTime.utc(2026, 7, 26, 8);
    final anchors = [SyncPageAnchor(byteOffset: 0, roundStart: header)];
    List<int> varint(int v) {
      final out = <int>[];
      while (v >= 0x80) {
        out.add((v & 0x7f) | 0x80);
        v >>= 7;
      }
      return [...out, v];
    }

    // Fields 4 (max HR), 6 (float), 26 (end), 27 (nested bytes).
    Uint8List message(int? end) => Uint8List.fromList([
      0x20,
      ...varint(191),
      0x35,
      0,
      0,
      0xd2,
      0x40,
      if (end != null) ...[0xd0, 0x01, ...varint(end)],
      0xda,
      0x01,
      3,
      0x1a,
      0x1a,
      0x1a,
    ]);

    test('cursor: field 26 when later than the header, plus 1 s', () {
      final end = header.add(const Duration(minutes: 19));

      expect(
        nextCursorFor(
          strapRecordType(0x3B)!,
          message(end.millisecondsSinceEpoch ~/ 1000),
          anchors,
          now,
        ),
        end.add(const Duration(seconds: 1)),
      );
    });

    test('cursor: no field 26, or one before the header, is header + 1 s', () {
      final expected = header.add(const Duration(seconds: 1));

      expect(
        nextCursorFor(strapRecordType(0x3B)!, message(null), anchors, now),
        expected,
      );
      expect(
        nextCursorFor(
          strapRecordType(0x3B)!,
          message(header.millisecondsSinceEpoch ~/ 1000 - 600),
          anchors,
          now,
        ),
        expected,
      );
    });

    test('an empty transfer sends no cursor', () {
      expect(
        nextCursorFor(strapRecordType(0x3B)!, Uint8List(0), anchors, now),
        isNull,
      );
    });
  });

  test('0x0D cursor is the last record time + 1 s for every version', () {
    final t = DateTime.utc(2026, 7, 26, 8);
    final sec = t.millisecondsSinceEpoch ~/ 1000;
    final ts = [for (var i = 0; i < 4; i++) (sec >> (8 * i)) & 0xff];
    const sizes = {1: 69, 2: 97, 3: 97, 4: 99, 5: 102};
    for (final e in sizes.entries) {
      final raw = Uint8List.fromList([
        e.key,
        ...ts,
        ...List.filled(e.value - 5, 0),
      ]);

      expect(
        nextCursorFor(strapRecordType(0x0D)!, raw, [
          SyncPageAnchor(byteOffset: 0, roundStart: t),
        ], now),
        t.add(const Duration(seconds: 1)),
        reason: 'v${e.key}',
      );
    }
  });

  test('keep-cursor and single-START types never produce a cursor', () {
    for (final code in [
      ...keepCursorTypes,
      ...singleStartTypes.where((c) => !singleStartCursorTypes.contains(c)),
    ]) {
      expect(
        nextCursorFor(
          strapRecordType(code) ?? StrapRecordType(code, 'x'),
          Uint8List.fromList(List.filled(40, 1)),
          [SyncPageAnchor(byteOffset: 0, roundStart: now)],
          now,
        ),
        isNull,
        reason: '$code',
      );
    }
  });

  test('a computed next cursor more than an hour ahead is written as now', () {
    final start = now.add(const Duration(hours: 2));
    final raw = Uint8List.fromList(List.filled(12, 1));

    expect(
      nextCursorFor(strapRecordType(0x01)!, raw, [
        SyncPageAnchor(byteOffset: 0, roundStart: start),
      ], now),
      now,
    );
  });

  test('a computed next cursor 30 minutes ahead is kept', () {
    final start = now.add(const Duration(minutes: 30));
    final raw = Uint8List.fromList(List.filled(12, 1));

    expect(
      nextCursorFor(strapRecordType(0x01)!, raw, [
        SyncPageAnchor(byteOffset: 0, roundStart: start),
      ], now),
      start.add(const Duration(minutes: 3)),
    );
  });
}
