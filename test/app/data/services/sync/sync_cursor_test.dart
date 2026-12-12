import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/models/sync_coverage.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/services/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/app/data/services/sync/dump_status.dart';
import 'package:heliolytics/app/data/services/sync/sync_fetcher.dart';
import 'package:heliolytics/app/data/services/sync/sync_window.dart';
import 'package:heliolytics/app/data/services/sync/sync_window_plan.dart';

import 'sync_fetcher_test.dart' show FakeBand;

void main() {
  final now = DateTime.utc(2026, 7, 26, 12);
  const overlap = Duration(minutes: syncCoverageOverlapMinutes);
  final mark = DateTime.utc(2026, 7, 26, 9, 30, 42);

  SyncCoverage coverage(Map<String, DateTime?> extra) => SyncCoverage(
    hasData: true,
    dataThrough: now,
    types: {
      for (final code in SyncCoverage.measuredTypeCodes) code: null,
      ...extra,
    },
  );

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
          jobParts: const ['ch0001_08', 'ch0001_0C'],
          now: now,
        );

        expect(
          SyncWindow.sinceForJob(plan, 'ch0001_08'),
          mark.subtract(overlap),
        );
        expect(SyncWindow.sinceForJob(plan, 'ch0001_0C'), historyStart);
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
    Map<String, dynamic> json(Map<String, Object?> extra) => {
      'hasData': true,
      'types': {
        for (final code in SyncCoverage.measuredTypeCodes) code: null,
        ...extra,
      },
    };

    test('parses cursors of raw-only types and channel jobs', () {
      final parsed = SyncCoverage.fromJson(
        json({
          '0x26': '2026-07-26T09:30:42Z',
          'ch0001_08': '2026-07-26T10:00:00+05:30',
        }),
      );

      expect(parsed.types['0x26'], mark);
      expect(parsed.types['ch0001_08'], DateTime.utc(2026, 7, 26, 4, 30));
    });

    test('the raw-only and job rows may be absent', () {
      expect(
        SyncCoverage.fromJson(json({})).types.containsKey('0x26'),
        isFalse,
      );
    });

    test('an unknown key is a protocol error', () {
      expect(
        () => SyncCoverage.fromJson(json({'0xEE': null})),
        throwsA(anything),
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
            .where((e) => e.code != '0x05' && e.code != '0x06')
            .every((e) => e.cursor == null),
        isTrue,
      );
    });
  });

  test('keep-cursor and single-START types never produce a cursor', () {
    for (final code in [...keepCursorTypes, ...singleStartTypes]) {
      expect(
        nextCursorFor(
          strapRecordType(code) ?? StrapRecordType(code, 'x'),
          Uint8List.fromList(List.filled(40, 1)),
          [SyncPageAnchor(byteOffset: 0, roundStart: now)],
        ),
        isNull,
        reason: '$code',
      );
    }
  });
}
