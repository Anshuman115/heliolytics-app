import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/models/sync_coverage.dart';
import 'package:heliolytics/app/data/services/strap/capabilities/strap_advertised_types.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/services/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/app/data/services/sync/dump_entry.dart';
import 'package:heliolytics/app/data/services/sync/dump_status.dart';
import 'package:heliolytics/app/data/services/sync/sync_fetcher.dart';
import 'package:heliolytics/app/data/services/sync/sync_window.dart';
import 'package:heliolytics/app/data/services/sync/sync_window_plan.dart';

import 'sync_fetcher_test.dart' show FakeBand;

const _unknownTypes = [0x08, 0x0B, 0x11, 0x1E, 0x30, 0x3F, 0x40];

List<int> _u32(DateTime t) {
  final s = t.millisecondsSinceEpoch ~/ 1000;
  return [for (var i = 0; i < 4; i++) (s >> (8 * i)) & 0xff];
}

/// A v5 PAI record stamped [t]: version, time, 97 filler bytes.
List<int> _pai(DateTime t) => [0x05, ..._u32(t), ...List.filled(97, 0x22)];

void main() {
  final since = DateTime.utc(2026, 7, 26, 6);
  final jobSince = DateTime.utc(2026, 7, 25, 6);
  final plan = SyncWindowPlan(
    perTypeSince: {for (final code in productionFetchTypeCodes) code: since},
    perJobSince: {paiChannelJobPart: jobSince},
    logLines: const [],
  );
  final page = [SyncPageAnchor(byteOffset: 0, roundStart: since)];

  DumpEntry entry(payload, String code) =>
      payload.catalog.chunked.firstWhere((e) => e.code == code);

  group('single-START and unknown-layout types', () {
    test('each is requested once per sync, from its own cursor', () async {
      final client = FakeBand();
      final cursors = {
        for (final (i, code) in productionFetchTypeCodes.indexed)
          code: DateTime.utc(2026, 3, 1, i),
      };

      await fetchSession(
        client: client,
        deviceMac: null,
        plan: SyncWindowPlan(perTypeSince: cursors, logLines: const []),
      );

      for (final code in [0x12, 0x39, 0x2C, ..._unknownTypes]) {
        expect(client.requested.where((c) => c == code), hasLength(1));
        if (code == 0x2C) continue;
        final key = strapRecordKey(code);
        expect(client.windows[client.requested.indexOf(code)], cursors[key]);
      }
    });

    test('the unknown types run last, after 0x55, and 0x07 is never asked',
        () async {
      final client = FakeBand();
      await fetchSession(client: client, deviceMac: null, plan: plan);

      expect(client.requested, isNot(contains(0x07)));
      expect(
        client.requested.sublist(client.requested.indexOf(0x55) + 1),
        _unknownTypes,
      );
    });

    test('their bytes upload raw and none moves a cursor', () async {
      final payload = await fetchSession(
        client: FakeBand(
          bytesByCode: {
            for (final c in _unknownTypes) c: [1, 2, 3, 4],
          },
          segments: page,
        ),
        deviceMac: null,
        plan: plan,
      );

      for (final code in _unknownTypes) {
        final e = entry(payload, strapRecordKey(code));
        expect(e.status, DumpStatus.ok);
        expect(e.file, '${strapRecordKey(code)}_raw.bin');
        expect(e.cursor, isNull, reason: strapRecordKey(code));
        expect(payload.rawByCode[strapRecordKey(code)], [1, 2, 3, 4]);
      }
    });

    test('a refused START is rejected, listed and moves no cursor', () async {
      final payload = await fetchSession(
        client: FakeBand(
          bytesByCode: {
            0x08: [1, 2, 3, 4],
          },
          expectedByCode: {0x08: -1},
          outcomeByCode: {0x08: TypeFetchOutcome.refused},
          segments: page,
        ),
        deviceMac: null,
        plan: plan,
      );

      final e = entry(payload, '0x08');
      expect(e.cursor, isNull);
      expect(payload.incompleteTypes['0x08'], TypeFetchOutcome.refused);
    });

    test('0x12 saves its last record time + 1 s', () async {
      final t = DateTime.utc(2026, 7, 26, 8, 0, 10);
      final payload = await fetchSession(
        client: FakeBand(
          bytesByCode: {
            0x12: [..._u32(t), 60],
          },
          segments: page,
        ),
        deviceMac: null,
        plan: plan,
      );

      expect(entry(payload, '0x12').cursor, t.add(const Duration(seconds: 1)));
    });

    test('0x39 and 0x02 page by the table: 0x39 saves no cursor, 0x02 last '
        'ts + 1 s', () async {
      final t = DateTime.utc(2026, 7, 26, 8, 0, 10);
      final payload = await fetchSession(
        client: FakeBand(
          bytesByCode: {
            0x39: [..._u32(t), ...List.filled(565, 1)],
            0x02: [..._u32(t), 0x16, 70],
          },
          segments: page,
        ),
        deviceMac: null,
        plan: plan,
      );

      expect(entry(payload, '0x39').cursor, isNull);
      expect(entry(payload, '0x02').cursor, t.add(const Duration(seconds: 1)));
    });

    test('a type the strap does not advertise is not requested', () async {
      final client = FakeBand(advertised: _advertised([0x01, 0x12]));

      await fetchSession(client: client, deviceMac: null, plan: plan);

      expect(client.requested, unorderedEquals([0x01, 0x12]));
    });
  });

  group('0x2C once per local day', () {
    test('starts at local midnight and saves that START', () async {
      final clock = DateTime.utc(2026, 7, 26, 12);
      final payload = await fetchSession(
        client: FakeBand(),
        deviceMac: null,
        plan: plan,
        now: () => clock,
      );

      final local = clock.toLocal();
      expect(
        entry(payload, '0x2C').cursor,
        DateTime(local.year, local.month, local.day),
      );
    });

    test('a plan that already ran it today skips it', () async {
      final client = FakeBand();
      final skipPlan = SyncWindowPlan(
        perTypeSince: plan.perTypeSince,
        skipTypes: const {'0x2C': 'already fetched today'},
        logLines: const [],
      );

      final payload = await fetchSession(
        client: client,
        deviceMac: null,
        plan: skipPlan,
      );

      expect(client.requested, isNot(contains(0x2C)));
      expect(entry(payload, '0x2C').status, DumpStatus.unknown);
    });
  });

  group('sleep module gates 0x42', () {
    test('version 2 or more requests it', () async {
      final client = FakeBand(moduleVersions: {sleepEndpoint: 2});

      await fetchSession(client: client, deviceMac: null, plan: plan);

      expect(client.requested, contains(0x42));
    });

    for (final versions in [
      <int, int>{sleepEndpoint: 1},
      <int, int>{},
    ]) {
      test('version ${versions[sleepEndpoint] ?? 0} skips it', () async {
        final client = FakeBand(moduleVersions: versions);

        final payload = await fetchSession(
          client: client,
          deviceMac: null,
          plan: plan,
        );

        expect(client.requested, isNot(contains(0x42)));
        expect(entry(payload, '0x42').status, DumpStatus.unknown);
      });
    }
  });

  group('PAI channel job', () {
    final t1 = DateTime.utc(2026, 7, 25, 20);
    final t2 = DateTime.utc(2026, 7, 26, 5);
    final reply = Uint8List.fromList([
      0x0d,
      0x00,
      0x02,
      ..._pai(t1),
      ..._pai(t2),
    ]);
    final ok = (reply: reply, outcome: TypeFetchOutcome.complete);

    test('version 5 runs `0C since` before 0x0D, each on its own cursor, '
        'and uploads the reply with its header', () async {
      late FakeBand client;
      var jobBeforeType = false;
      client = FakeBand(
        moduleVersions: {sleepEndpoint: 2, paiEndpoint: 5},
        channelResult: ok,
        onFetch: (code) {
          if (code == 0x0D) jobBeforeType = client.channelJobs.isNotEmpty;
        },
      );

      final payload = await fetchSession(
        client: client,
        deviceMac: null,
        plan: plan,
      );

      expect(jobBeforeType, isTrue);
      final job = client.channelJobs.single;
      expect((job.endpoint, job.op, job.since), (paiEndpoint, 0x0C, jobSince));
      expect(client.windows[client.requested.indexOf(0x0D)], since);
      expect(payload.rawByCode[paiChannelJobPart], reply);
      final e = entry(payload, paiChannelJobPart);
      expect(e.file, 'ch0022_0c_raw.bin');
      expect(e.cursor, t2.add(const Duration(seconds: 1)));
    });

    test('records dated before 2024 are kept: no time filter', () async {
      final old = Uint8List.fromList([
        0x0d,
        0x00,
        0x01,
        ..._pai(DateTime.utc(2020, 1, 2)),
      ]);
      final payload = await fetchSession(
        client: FakeBand(
          moduleVersions: {sleepEndpoint: 2, paiEndpoint: 5},
          channelResult: (reply: old, outcome: TypeFetchOutcome.complete),
        ),
        deviceMac: null,
        plan: plan,
      );

      expect(payload.rawByCode[paiChannelJobPart], old);
    });

    for (final versions in [
      <int, int>{sleepEndpoint: 2, paiEndpoint: 4},
      <int, int>{sleepEndpoint: 2},
    ]) {
      test('version ${versions[paiEndpoint] ?? 0} skips the job and still '
          'runs 0x0D', () async {
        final client = FakeBand(moduleVersions: versions, channelResult: ok);

        final payload = await fetchSession(
          client: client,
          deviceMac: null,
          plan: plan,
        );

        expect(client.channelJobs, isEmpty);
        expect(client.requested, contains(0x0D));
        expect(
          payload.catalog.chunked.any((e) => e.code == paiChannelJobPart),
          isFalse,
        );
      });
    }

    test('status other than 0 is an empty job with no cursor', () async {
      final payload = await fetchSession(
        client: FakeBand(
          moduleVersions: {sleepEndpoint: 2, paiEndpoint: 5},
          channelResult: (
            reply: Uint8List.fromList([0x0d, 0x02, 0x00]),
            outcome: TypeFetchOutcome.complete,
          ),
        ),
        deviceMac: null,
        plan: plan,
      );

      final e = entry(payload, paiChannelJobPart);
      expect(e.status, DumpStatus.empty);
      expect(e.cursor, isNull);
      expect(payload.rawByCode.containsKey(paiChannelJobPart), isFalse);
    });

    test('a job with no reply is listed incomplete, uploads nothing, and '
        '0x0D still runs', () async {
      final client = FakeBand(
        moduleVersions: {sleepEndpoint: 2, paiEndpoint: 5},
      );

      final payload = await fetchSession(
        client: client,
        deviceMac: null,
        plan: plan,
      );

      expect(
        payload.incompleteTypes[paiChannelJobPart],
        TypeFetchOutcome.timedOut,
      );
      expect(entry(payload, paiChannelJobPart).cursor, isNull);
      expect(client.requested, contains(0x0D));
    });

    test('a lost link during the job stops the sync', () async {
      final client = FakeBand(
        moduleVersions: {sleepEndpoint: 2, paiEndpoint: 5},
        channelResult: (
          reply: Uint8List(0),
          outcome: TypeFetchOutcome.disconnected,
        ),
      );

      await expectLater(
        fetchSession(client: client, deviceMac: null, plan: plan),
        throwsA(isA<BandLinkDisconnectedException>()),
      );
    });
  });

  group('pushed types', () {
    FakeBand pushing(Map<int, List<int>> pushesOnFetch) {
      late FakeBand client;
      client = FakeBand(
        onFetch: (code) {
          final pushes = pushesOnFetch[code];
          if (pushes != null) client.pushed.addAll(pushes);
        },
      );
      return client;
    }

    test('a push during a transfer runs that type right after the current '
        'one', () async {
      final client = pushing({
        0x3A: [0x46],
      });

      await fetchSession(client: client, deviceMac: null, plan: plan);

      final order = client.requested;
      expect(order.indexOf(0x46), order.indexOf(0x3A) + 1);
      expect(order.where((c) => c == 0x46), hasLength(1));
    });

    test('a push for a type already fetched fetches it again, with one '
        'catalog entry', () async {
      final client = pushing({
        0x46: [0x3A],
      });

      final payload = await fetchSession(
        client: client,
        deviceMac: null,
        plan: plan,
      );

      expect(client.requested.where((c) => c == 0x3A), hasLength(2));
      expect(
        payload.catalog.chunked.where((e) => e.code == '0x3A'),
        hasLength(1),
      );
    });

    test('two pushes for the same type run it once', () async {
      final client = pushing({
        0x3A: [0x46, 0x46],
      });

      await fetchSession(client: client, deviceMac: null, plan: plan);

      expect(client.requested.where((c) => c == 0x46), hasLength(1));
    });

    test('a push for the workout pair runs the pair again', () async {
      final client = pushing({
        0x46: [0x05],
      });

      final payload = await fetchSession(
        client: client,
        deviceMac: null,
        plan: plan,
      );

      expect(
        client.exchanges.map((e) => e.code).where((c) => c == 0x05).length,
        greaterThan(2),
      );
      expect(
        payload.catalog.chunked.where((e) => e.code == '0x05'),
        hasLength(1),
      );
      expect(
        payload.catalog.chunked.where((e) => e.code == '0x06'),
        hasLength(1),
      );
    });
  });

  group('plan', () {
    final clock = DateTime.utc(2026, 7, 26, 12);
    const overlap = Duration(minutes: syncCoverageOverlapMinutes);

    test('the default plan carries the PAI job from its own row', () {
      final row = DateTime.utc(2026, 7, 26, 9);
      final built = SyncWindow.plan(
        coverage: _coverage({paiChannelJobPart: row}),
        now: clock,
      );

      expect(
        SyncWindow.sinceForJob(built, paiChannelJobPart),
        row.subtract(overlap),
      );
    });

    test('no job row is the first-sync floor', () {
      final built = SyncWindow.plan(coverage: _coverage({}), now: clock);

      expect(SyncWindow.sinceForJob(built, paiChannelJobPart), historyStart);
    });

    test('0x42: stored cursor - 1 s; none: now', () {
      final row = DateTime.utc(2026, 7, 26, 9);

      expect(
        SyncWindow.sinceForType(
          SyncWindow.plan(coverage: _coverage({'0x42': row}), now: clock),
          '0x42',
        ),
        row.subtract(const Duration(seconds: 1)),
      );
      expect(
        SyncWindow.sinceForType(
          SyncWindow.plan(coverage: _coverage({}), now: clock),
          '0x42',
        ),
        clock,
      );
    });

    test('0x39 reads 0x38\'s cursor', () {
      final built = SyncWindow.plan(coverage: _coverage({}), now: clock);

      expect(
        SyncWindow.sinceForType(built, '0x39'),
        SyncWindow.sinceForType(built, '0x38'),
      );
    });

    test('keep-cursor types start at their row as stored, no overlap', () {
      final row = DateTime.utc(2026, 7, 26, 9);
      final built = SyncWindow.plan(
        coverage: _coverage({'0x08': row}),
        now: clock,
      );

      expect(SyncWindow.sinceForType(built, '0x08'), row);
    });

    test(
      '0x2C runs when its mark is from another day, not when from today',
      () {
        final today = SyncWindow.plan(
          coverage: _coverage({'0x2C': clock}),
          now: clock,
        );
        final older = SyncWindow.plan(
          coverage: _coverage({
            '0x2C': clock.subtract(const Duration(days: 2)),
          }),
          now: clock,
        );

        expect(today.skipTypes.keys, ['0x2C']);
        expect(older.skipTypes, isEmpty);
      },
    );
  });
}

/// [rows] by part key, split as the server sends them: measured types (except
/// 0x46) in `types`, everything else in `cursors`.
SyncCoverage _coverage(Map<String, DateTime?> rows) {
  bool inTypes(String key) =>
      SyncCoverage.measuredTypeCodes.contains(key) &&
      key != SyncCoverage.cursorOnlyMeasuredCode;
  return SyncCoverage(
    hasData: true,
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

StrapAdvertisedTypes _advertised(List<int> types) =>
    StrapAdvertisedTypes.fromReply(
      Uint8List.fromList([
        0x10, 0x00, 0x01, 0x01, 0x00, types.length, 0x00, //
        for (final t in types) ...[t, 0x00],
      ]),
    )!;
