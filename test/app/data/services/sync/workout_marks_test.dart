import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/sync_coverage.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/services/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/app/data/services/sync/dump_status.dart';
import 'package:heliolytics/app/data/services/sync/ingest_request_encoder.dart';
import 'package:heliolytics/app/data/services/sync/sync_fetcher.dart';
import 'package:heliolytics/app/data/services/sync/sync_payload.dart';
import 'package:heliolytics/app/data/services/sync/sync_payload_split.dart';
import 'package:heliolytics/app/data/services/sync/sync_window.dart';
import 'package:heliolytics/app/data/services/sync/sync_window_plan.dart';
import 'package:heliolytics/app/data/services/sync/workout_pair_fetcher.dart';

import 'sync_fetcher_test.dart' show FakeBand;

/// Fixed, synthetic facts. No real account, device or health value appears in
/// the fixtures this file compares.
final DateTime wp2Now = DateTime.utc(2026, 12, 1, 9);
final DateTime wp2Track = DateTime.utc(2026, 12, 1, 7, 10);
final DateTime wp2Mark = wp2Track.add(const Duration(seconds: 1));
const String wp2Mac = '02:00:00:00:00:01';
const String _fixtureFolder = 'test/fixtures/sync/wp2';

TypeFetchResult summaryStep(
  DateTime track, {
  DateTime? header,
  Uint8List? raw,
}) => (
  raw: raw ?? wp2SummaryBlob(track),
  expected: 1,
  outcome: TypeFetchOutcome.complete,
  roundStart: header ?? track,
  roundSegments: const <SyncPageAnchor>[],
);

TypeFetchResult detailStep(DateTime track, {Uint8List? raw}) => (
  raw: raw ?? wp2DetailPage(track),
  expected: 1,
  outcome: TypeFetchOutcome.complete,
  roundStart: track,
  roundSegments: const <SyncPageAnchor>[],
);

TypeFetchResult emptySummaryStep() => (
  raw: Uint8List(0),
  expected: 0,
  outcome: TypeFetchOutcome.complete,
  roundStart: null,
  roundSegments: const <SyncPageAnchor>[],
);

SyncWindowPlan wp2Plan(
  DateTime since, {
  String? extraCode,
  DateTime? extraSince,
}) => SyncWindowPlan(
  perTypeSince: {
    '0x05': since,
    '0x06': since,
    if (extraCode != null) extraCode: extraSince ?? since,
  },
  logLines: const [],
);

Future<SyncPayload> wp2Fetch(
  DateTime since, {
  List<TypeFetchResult>? steps,
  String? extraCode,
  Map<int, List<int>> bytesByCode = const {},
  Map<int, DateTime> roundStartByCode = const {},
  List<SyncPageAnchor> segments = const [],
}) => fetchSession(
  client: FakeBand(
    workoutSteps:
        steps ??
        [
          summaryStep(wp2Track),
          detailStep(wp2Track),
          emptySummaryStep(),
        ],
    bytesByCode: bytesByCode,
    roundStartByCode: roundStartByCode,
    segments: segments,
  ),
  deviceMac: wp2Mac,
  plan: wp2Plan(since, extraCode: extraCode),
  types: [
    if (extraCode == '0x01') strapRecordType(0x01)!,
    strapRecordType(0x05)!,
    strapRecordType(0x06)!,
  ],
  now: () => wp2Now,
);

/// The outgoing catalog object of one encoded upload.
Map<String, dynamic> catalogOf(EncodedIngestRequest request) {
  final text = latin1.decode(request.body);
  final name = text.indexOf('name="catalog"');
  expect(name, isNonNegative, reason: 'the body carries catalog.json');
  final start = text.indexOf('\r\n\r\n', name) + 4;
  final end = text.indexOf('\r\n--', start);
  return jsonDecode(text.substring(start, end)) as Map<String, dynamic>;
}

Map<String, dynamic> fixture(String name) =>
    jsonDecode(File('$_fixtureFolder/$name').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  final encoder = IngestRequestEncoder();
  final pairSince = wp2Track.subtract(const Duration(minutes: 1));

  group('window', () {
    SyncCoverage coverage({
      Map<String, DateTime?> types = const {},
      Map<String, DateTime> cursors = const {},
    }) => SyncCoverage(
      hasData: true,
      types: {
        for (final code in SyncCoverage.measuredTypeCodes) code: null,
        ...types,
      },
      cursors: cursors,
    );

    test('an empty first sync starts workouts at the history floor', () {
      final plan = SyncWindow.plan(coverage: coverage(), now: wp2Now);

      expect(SyncWindow.sinceForType(plan, '0x05'), historyStart);
      expect(SyncWindow.sinceForType(plan, '0x06'), historyStart);
    });

    test('a shared transfer cursor drives both workouts, less the overlap', () {
      final plan = SyncWindow.plan(
        coverage: coverage(
          cursors: {'0x05': wp2Mark, '0x06': wp2Mark},
        ),
        now: wp2Now,
      );

      final expected = wp2Mark.subtract(
        const Duration(minutes: syncCoverageOverlapMinutes),
      );
      expect(SyncWindow.sinceForType(plan, '0x05'), expected);
      expect(
        SyncWindow.sinceForType(plan, '0x06'),
        expected,
        reason: '0x06 takes the same START as 0x05',
      );
    });

    test('old stored workout marks in types are ignored; cursors decide', () {
      final plan = SyncWindow.plan(
        coverage: coverage(types: {'0x05': wp2Track, '0x06': wp2Track}),
        now: wp2Now,
      );

      expect(
        SyncWindow.sinceForType(plan, '0x05'),
        historyStart,
        reason: 'an old client stored the measured time, not the transfer mark',
      );
      expect(SyncWindow.sinceForType(plan, '0x06'), historyStart);
    });

    test('a one-sided pair reads from history START, never the other mark', () {
      // Spec: a missing 05/06 shared mark means history START. Taking the
      // present side's mark would skip every workout the missing side never
      // transferred.
      for (final present in ['0x05', '0x06']) {
        final plan = SyncWindow.plan(
          coverage: coverage(cursors: {present: wp2Mark}),
          now: wp2Now,
        );
        expect(SyncWindow.sinceForType(plan, '0x05'), historyStart);
        expect(SyncWindow.sinceForType(plan, '0x06'), historyStart);
      }
    });

    test('a mismatched pair resumes from the earlier mark', () {
      const overlap = Duration(minutes: syncCoverageOverlapMinutes);
      final earlier = wp2Mark.subtract(const Duration(hours: 1));
      final mismatched = SyncWindow.plan(
        coverage: coverage(cursors: {'0x05': earlier, '0x06': wp2Mark}),
        now: wp2Now,
      );
      expect(
        SyncWindow.sinceForType(mismatched, '0x05'),
        earlier.subtract(overlap),
      );
      expect(
        SyncWindow.sinceForType(mismatched, '0x06'),
        earlier.subtract(overlap),
      );
    });

    test('a future stored mark is repaired before the overlap', () {
      final plan = SyncWindow.plan(
        coverage: coverage(
          cursors: {
            '0x05': wp2Now.add(const Duration(hours: 2)),
            '0x06': wp2Now.add(const Duration(hours: 2)),
          },
        ),
        now: wp2Now,
      );

      final start = SyncWindow.sinceForType(plan, '0x05');
      expect(start.isBefore(wp2Now), isTrue);
      expect(
        start,
        wp2Now
            .subtract(const Duration(hours: 48))
            .subtract(
              const Duration(minutes: syncCoverageOverlapMinutes),
            ),
      );
      expect(SyncWindow.sinceForType(plan, '0x06'), start);
    });
  });

  group('marks and ids', () {
    test('one complete pair advances both marks and tags the detail', () async {
      final payload = await wp2Fetch(pairSince);

      final summary = payload.catalog.chunked.firstWhere(
        (e) => e.code == '0x05',
      );
      final detail = payload.catalog.chunked.firstWhere((e) => e.code == '0x06');

      expect(summary.cursor, wp2Mark);
      expect(detail.cursor, wp2Mark);
      expect(detail.roundSegments.single.workoutTrackId, _seconds(wp2Track));
      expect(summary.roundSegments.single.workoutTrackId, isNull);
      expect(payload.incompleteTypes, isEmpty);
    });

    test('a confirmed-empty detail travels with a mark and no bytes', () async {
      final payload = await wp2Fetch(
        pairSince,
        steps: [
          summaryStep(wp2Track),
          detailStep(wp2Track, raw: Uint8List(0)),
          emptySummaryStep(),
        ],
      );

      final summary = payload.catalog.chunked.firstWhere(
        (e) => e.code == '0x05',
      );
      final detail = payload.catalog.chunked.firstWhere((e) => e.code == '0x06');
      expect(summary.cursor, wp2Mark);
      expect(detail.status, DumpStatus.empty);
      expect(detail.cursor, wp2Mark);
      expect(detail.roundSegments, isEmpty);
      expect(payload.rawByCode.containsKey('0x06'), isFalse);
    });

    test('mismatched stored marks with no new workout converge past both', () async {
      final lower = wp2Now.subtract(const Duration(hours: 5));
      final higher = wp2Now.subtract(const Duration(hours: 2));
      final plan = SyncWindow.plan(
        coverage: SyncCoverage(
          hasData: true,
          types: {
            for (final code in SyncCoverage.measuredTypeCodes) code: null,
          },
          cursors: {'0x05': lower, '0x06': higher},
        ),
        now: wp2Now,
      );
      expect(plan.workoutMarkFloor, higher);

      final payload = await fetchSession(
        client: FakeBand(workoutSteps: [emptySummaryStep()]),
        deviceMac: wp2Mac,
        plan: plan,
        types: [strapRecordType(0x05)!, strapRecordType(0x06)!],
        now: () => wp2Now,
      );

      for (final code in ['0x05', '0x06']) {
        final entry = payload.catalog.chunked.firstWhere((e) => e.code == code);
        expect(entry.cursor, higher, reason: '$code never moves backward');
        expect(entry.toJson()['cursor'], _iso(higher));
      }
    });

    test('two syncs past the last track do not page the whole history again', () async {
      final coverage = SyncCoverage(
        hasData: true,
        types: {for (final code in SyncCoverage.measuredTypeCodes) code: null},
        cursors: {'0x05': wp2Mark, '0x06': wp2Mark},
      );
      final start = SyncWindow.sinceForType(
        SyncWindow.plan(coverage: coverage, now: wp2Now),
        '0x05',
      );

      var served = 0;
      Future<TypeFetchResult> exchange(
        int code,
        DateTime since, {
        required Duration timeLeft,
      }) async {
        served++;
        if (code == 0x06) return detailStep(wp2Track);
        if (served <= 1) {
          return summaryStep(wp2Track, header: since);
        }
        return emptySummaryStep();
      }

      final job = await WorkoutPairFetcher(
        fetchExchange: exchange,
        now: () => wp2Now,
      ).fetch(start, deadline: wp2Now.add(const Duration(hours: 1)));

      expect(
        served,
        lessThanOrEqualTo(3),
        reason: 'one overlapping page, never the 43-page history',
      );
      expect(job.summarySegments, hasLength(1));
      expect(job.cursor, wp2Mark);
    });
  });

  group('pair completeness', () {
    test('an empty first sync sends no workout mark', () async {
      final payload = await wp2Fetch(
        historyStart,
        steps: [emptySummaryStep()],
      );

      for (final code in ['0x05', '0x06']) {
        final entry = payload.catalog.chunked.firstWhere((e) => e.code == code);
        expect(entry.cursor, isNull);
        expect(entry.status, DumpStatus.empty);
      }
      expect(payload.rawByCode, isEmpty);
    });

    test('a failed detail leaves both entries without a mark', () async {
      final payload = await wp2Fetch(
        pairSince,
        steps: [
          summaryStep(wp2Track),
          (
            raw: Uint8List(0),
            expected: -1,
            outcome: TypeFetchOutcome.refused,
            roundStart: null,
            roundSegments: const <SyncPageAnchor>[],
          ),
        ],
      );

      for (final code in ['0x05', '0x06']) {
        final entry = payload.catalog.chunked.firstWhere((e) => e.code == code);
        expect(entry.cursor, isNull, reason: '$code carries no mark');
        expect(entry.toJson().containsKey('cursor'), isFalse);
      }
    });

    test('a skipped summary page withholds both marks', () async {
      final payload = await wp2Fetch(
        pairSince,
        steps: [
          summaryStep(wp2Track, raw: Uint8List.fromList([1, 2, 3])),
          summaryStep(wp2Track.add(const Duration(minutes: 1))),
          detailStep(wp2Track.add(const Duration(minutes: 1))),
          emptySummaryStep(),
        ],
      );

      for (final code in ['0x05', '0x06']) {
        final entry = payload.catalog.chunked.firstWhere((e) => e.code == code);
        expect(entry.cursor, isNull, reason: '$code carries no mark');
      }
    });

    test('a stub page stamped with another start gets no id', () async {
      // The stub embeds the summary's start, but the strap stamped it with a
      // start no summary owns, so the embedded time is not used.
      final stamped = wp2Track.add(const Duration(hours: 1));
      final stub = Uint8List.fromList([
        ...wp2DetailPage(wp2Track),
        ...List.filled(16, 0),
      ]);
      final payload = await wp2Fetch(
        pairSince,
        steps: [
          summaryStep(wp2Track),
          detailStep(stamped, raw: stub),
          emptySummaryStep(),
        ],
      );

      final detail = payload.catalog.chunked.firstWhere(
        (e) => e.code == '0x06',
      );
      expect(detail.roundSegments.single.workoutTrackId, isNull);
      expect(detail.cursor, wp2Mark, reason: 'the mark depends on the summary');
    });

    test('a detail for no summary on the page gets no id', () async {
      final payload = await wp2Fetch(
        pairSince,
        steps: [
          summaryStep(wp2Track),
          detailStep(wp2Track.add(const Duration(minutes: 1))),
          emptySummaryStep(),
        ],
      );

      final detail = payload.catalog.chunked.firstWhere((e) => e.code == '0x06');
      expect(detail.roundSegments.single.workoutTrackId, isNull);
    });

    test('a future stored mark never moves the sent mark past now', () async {
      final future = wp2Now.add(const Duration(minutes: 30));
      final payload = await wp2Fetch(
        pairSince,
        steps: [
          summaryStep(future),
          detailStep(future),
          emptySummaryStep(),
        ],
      );

      final summary = payload.catalog.chunked.firstWhere(
        (e) => e.code == '0x05',
      );
      expect(summary.cursor, wp2Now);
    });
  });

  group('0x46 mark', () {
    List<int> block(DateTime start, List<int> bpm) => [
      for (var i = 0; i < 4; i++)
        (start.millisecondsSinceEpoch ~/ 1000 >> (8 * i)) & 0xff,
      bpm.length & 0xff,
      (bpm.length >> 8) & 0xff,
      bpm.length >> 16 & 0xff,
      bpm.length >> 24 & 0xff,
      ...bpm,
    ];

    final anchors = [
      SyncPageAnchor(byteOffset: 0, roundStart: wp2Track),
    ];

    test('the latest block start plus one second, capped at now', () {
      final raw = Uint8List.fromList([
        ...block(wp2Track, [60, 61]),
        ...block(wp2Track.add(const Duration(minutes: 5)), [62, 63, 64]),
      ]);

      expect(
        nextCursorFor(strapRecordType(0x46)!, raw, anchors, wp2Now),
        wp2Track.add(const Duration(minutes: 5, seconds: 1)),
      );
      expect(
        nextCursorFor(
          strapRecordType(0x46)!,
          raw,
          anchors,
          wp2Track.add(const Duration(minutes: 5)),
        ),
        wp2Track.add(const Duration(minutes: 5)),
        reason: 'never past now',
      );
    });

    test('an empty or truncated page sends no cursor', () {
      expect(
        nextCursorFor(strapRecordType(0x46)!, Uint8List(0), anchors, wp2Now),
        isNull,
      );
      final truncated = Uint8List.fromList([
        ...block(wp2Track, [60]),
        0x01,
      ]);
      expect(
        nextCursorFor(strapRecordType(0x46)!, truncated, anchors, wp2Now),
        wp2Track.add(const Duration(seconds: 1)),
        reason: 'only whole blocks count',
      );
    });

    test('a complete transfer sends the mark; a failed one sends none', () async {
      final raw = block(wp2Track, [60, 61]);
      final plan = SyncWindowPlan(
        perTypeSince: {for (final code in productionFetchTypeCodes) code: wp2Track},
        logLines: const [],
      );
      final complete = await fetchSession(
        client: FakeBand(
          bytesByCode: {0x46: raw},
          segments: anchors,
        ),
        deviceMac: wp2Mac,
        plan: plan,
        types: [strapRecordType(0x46)!],
        now: () => wp2Now,
      );
      expect(
        complete.catalog.chunked.single.cursor,
        wp2Track.add(const Duration(seconds: 1)),
      );

      final failed = await fetchSession(
        client: FakeBand(
          bytesByCode: {0x46: raw},
          segments: anchors,
          outcomeByCode: {0x46: TypeFetchOutcome.badPage},
        ),
        deviceMac: wp2Mac,
        plan: plan,
        types: [strapRecordType(0x46)!],
        now: () => wp2Now,
      );
      expect(failed.catalog.chunked.single.cursor, isNull);
    });

    test('no stored mark starts at the history floor', () {
      final plan = SyncWindow.plan(
        coverage: SyncCoverage(
          hasData: true,
          types: {for (final code in SyncCoverage.measuredTypeCodes) code: null},
        ),
        now: wp2Now,
      );

      expect(SyncWindow.sinceForType(plan, '0x46'), historyStart);
    });
  });

  group('outgoing catalogs', () {
    test('a normal pair matches the sanitized fixture', () async {
      final payload = await wp2Fetch(pairSince);
      final catalog = catalogOf(await encoder.encode(payload));

      expect(catalog, fixture('catalog-normal-pair.json'));
    });

    test('a confirmed-empty 0x06 matches the sanitized fixture', () async {
      final payload = await wp2Fetch(
        pairSince,
        steps: [
          summaryStep(wp2Track),
          detailStep(wp2Track, raw: Uint8List(0)),
          emptySummaryStep(),
        ],
      );
      final catalog = catalogOf(await encoder.encode(payload));

      expect(catalog, fixture('catalog-confirmed-empty-06.json'));
    });

    test('a split upload keeps the file-less 0x06 with its 0x05', () async {
      final payload = await wp2Fetch(
        pairSince,
        steps: [
          summaryStep(wp2Track),
          detailStep(wp2Track, raw: Uint8List(0)),
          emptySummaryStep(),
        ],
        extraCode: '0x01',
        bytesByCode: {0x01: List.filled(80, 1)},
        roundStartByCode: {0x01: wp2Track},
        segments: [SyncPageAnchor(byteOffset: 0, roundStart: wp2Track)],
      );
      final parts = splitForUpload(payload, budgetBytes: 100);
      expect(parts, hasLength(2));

      final catalogs = [
        for (final part in parts) catalogOf(await encoder.encode(part)),
      ];
      expect(catalogs, fixtureList('catalog-split-upload.json'));
      expect(
        catalogs.first['chunked'].map((e) => e['code']),
        ['0x01'],
        reason: 'the pair entry does not stay behind in the first part',
      );
      final minute = (catalogs.first['chunked'] as List).single
          as Map<String, dynamic>;
      expect(minute['roundStart'], isNotNull);
      expect(minute['roundSegments'], isNotEmpty);
      expect(
        catalogs.last['chunked'].map((e) => e['code']),
        ['0x05', '0x06'],
        reason: 'the confirmed-empty 0x06 travels with its 0x05',
      );
      expect(
        catalogs.last['chunked'].every((e) => e['cursor'] == _iso(wp2Mark)),
        isTrue,
      );
      final detail = (catalogs.last['chunked'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((e) => e['code'] == '0x06');
      expect(detail['status'], 'empty');
      expect(detail['bytes'], 0);
    });

    test('a frozen retry keeps the same catalog and marks', () async {
      final payload = await wp2Fetch(pairSince);
      final first = catalogOf(await encoder.encode(payload));
      final retry = catalogOf(await encoder.encode(payload));

      expect(retry, first);
      expect(retry, fixture('catalog-retry.json'));
      expect(retry, fixture('catalog-normal-pair.json'));
    });
  });
}

List<Map<String, dynamic>> fixtureList(String name) => [
  for (final part
      in jsonDecode(File('$_fixtureFolder/$name').readAsStringSync())
          as List<dynamic>)
    part as Map<String, dynamic>,
];

int _seconds(DateTime at) => at.millisecondsSinceEpoch ~/ 1000;

String _iso(DateTime at) => at.toUtc().toIso8601String();

Uint8List wp2SummaryBlob(DateTime track) {
  final meta = <int>[
    0x08,
    ..._varint(track.millisecondsSinceEpoch ~/ 1000),
    0x18,
    92,
  ];
  return Uint8List.fromList([
    0x00,
    0x80,
    0x0a,
    0x03,
    0x32,
    0x2e,
    0x31,
    0x12,
    meta.length,
    ...meta,
    0x3a,
    0x02,
    0x08,
    0x01,
  ]);
}

Uint8List wp2DetailPage(DateTime track) {
  final millis = track.millisecondsSinceEpoch;
  return Uint8List.fromList([
    0x01,
    0x0c,
    0x70,
    0x73,
    0x6d,
    0x68,
    for (var index = 0; index < 6; index++) (millis >> (8 * index)) & 0xff,
  ]);
}

List<int> _varint(int value) {
  final out = <int>[];
  var remaining = value;
  while (remaining >= 0x80) {
    out.add((remaining & 0x7f) | 0x80);
    remaining >>= 7;
  }
  out.add(remaining);
  return out;
}
