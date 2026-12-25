import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/data/models/sync_coverage.dart';
import 'package:heliolytics/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/data/services/sync/dump_entry.dart';
import 'package:heliolytics/data/services/sync/dump_status.dart';
import 'package:heliolytics/data/services/sync/sync_fetcher.dart';
import 'package:heliolytics/data/services/sync/sync_payload.dart';
import 'package:heliolytics/data/services/sync/sync_window.dart';
import 'package:heliolytics/data/services/sync/sync_window_plan.dart';

import 'sync_fetcher_test.dart' show FakeBand;

// Scripted replies; replace them with captured bytes after the strap check.

List<int> _u32(DateTime t) {
  final s = t.millisecondsSinceEpoch ~/ 1000;
  return [for (var i = 0; i < 4; i++) (s >> (8 * i)) & 0xff];
}

Uint8List _reply(int op, List<List<int>> records, {int status = 0}) =>
    Uint8List.fromList([
      op + 1,
      status,
      records.length,
      for (final record in records) ...record,
    ]);

List<int> _record(DateTime t, int length) => [
  ..._u32(t),
  ...List.filled(length - 4, 0x11),
];

ChannelJobResult _ok(Uint8List reply) =>
    (reply: reply, outcome: TypeFetchOutcome.complete);

void main() {
  final day = DateTime.utc(2026, 12, 23, 18, 30);
  final now = DateTime.utc(2026, 12, 24, 9);
  final since = DateTime.utc(2026, 12, 20);

  final score = _reply(0x08, [_record(day, 44)]);
  final stress = _reply(0x0C, [_record(day, 14)]);
  final data = _reply(0x06, [
    _record(day.subtract(const Duration(hours: 2)), 9),
    _record(day.add(const Duration(minutes: 5)), 9),
  ]);
  final replies = {
    (readinessEndpoint, 0x08): _ok(score),
    (readinessEndpoint, 0x0C): _ok(stress),
    (readinessEndpoint, 0x06): _ok(data),
  };

  SyncWindowPlan plan(Map<String, DateTime> jobs) => SyncWindowPlan(
    perTypeSince: {for (final code in productionFetchTypeCodes) code: since},
    perJobSince: jobs,
    logLines: const [],
  );

  FakeBand band({
    int version = 3,
    Map<(int, int), ChannelJobResult>? answers,
    bool offered = true,
  }) => FakeBand(
    moduleVersions: {readinessEndpoint: version},
    offeredEndpoints: offered ? {readinessEndpoint} : const {},
    replies: answers ?? replies,
  );

  Future<SyncPayload> fetch(FakeBand client, {SyncWindowPlan? from}) =>
      fetchSession(
        client: client,
        deviceMac: null,
        plan: from ?? plan(const {}),
        now: () => now,
      );

  DumpEntry? entry(SyncPayload payload, String code) =>
      payload.catalog.chunked.where((e) => e.code == code).firstOrNull;

  test('08, 0C and 06 upload their reply and mark latest record + 1 s', () async {
    final client = band();

    final payload = await fetch(client);

    expect(client.channelJobs.map((j) => j.op), [0x08, 0x0C, 0x06]);
    for (final (part, raw, latest) in [
      (readinessScorePart, score, day),
      (readinessStressPart, stress, day),
      (readinessDataPart, data, day.add(const Duration(minutes: 5))),
    ]) {
      expect(payload.rawByCode[part], raw);
      expect(entry(payload, part)!.file, '${part}_raw.bin');
      expect(
        entry(payload, part)!.cursor,
        latest.add(const Duration(seconds: 1)),
      );
    }
  });

  test('below version 3 the stress threshold job is not asked', () async {
    final client = band(version: 2);

    final payload = await fetch(client);

    expect(client.channelJobs.map((j) => j.op), [0x08, 0x06]);
    expect(entry(payload, readinessStressPart), isNull);
  });

  test('status 2 uploads the header and moves no cursor', () async {
    final none = _reply(0x08, const [], status: 2);
    final payload = await fetch(
      band(answers: {...replies, (readinessEndpoint, 0x08): _ok(none)}),
    );

    expect(payload.rawByCode[readinessScorePart], none);
    expect(entry(payload, readinessScorePart)!.status, DumpStatus.ok);
    expect(entry(payload, readinessScorePart)!.cursor, isNull);
  });

  test('a strap without the endpoint is not asked', () async {
    final client = band(offered: false);

    final payload = await fetch(client);

    expect(client.channelJobs, isEmpty);
    expect(payload.rawByCode.keys.where(channelJobParts.contains), isEmpty);
  });

  test('a silent module ends the readiness jobs and fails nothing', () async {
    final client = band(answers: const {});

    final payload = await fetch(client);

    expect(client.channelJobs.map((j) => j.op), [0x08]);
    expect(payload.incompleteTypes, isEmpty);
    expect(entry(payload, readinessScorePart)!.status, DumpStatus.unknown);
    expect(entry(payload, readinessScorePart)!.cursor, isNull);
  });

  test('a lost link during a job keeps what the sync already read', () async {
    final payload = await fetch(
      band(
        answers: {
          (readinessEndpoint, 0x08): (
            reply: Uint8List(0),
            outcome: TypeFetchOutcome.disconnected,
          ),
        },
      ),
    );

    expect(entry(payload, '0x40'), isNotNull);
    expect(payload.incompleteTypes, isEmpty);
  });

  test('a garbled reply leaves its job out and the others run', () async {
    final payload = await fetch(
      band(
        answers: {
          ...replies,
          (readinessEndpoint, 0x08): (
            reply: Uint8List(0),
            outcome: TypeFetchOutcome.malformed,
          ),
        },
      ),
    );

    expect(payload.rawByCode.containsKey(readinessScorePart), isFalse);
    expect(payload.rawByCode[readinessDataPart], data);
  });

  test('a truncated record moves no cursor', () async {
    final cut = _reply(0x08, [_record(day, 43)]);
    final payload = await fetch(
      band(answers: {...replies, (readinessEndpoint, 0x08): _ok(cut)}),
    );

    expect(entry(payload, readinessScorePart)!.cursor, isNull);
  });

  test('the next sync resumes each job from its own mark, and the score '
      'request never starts past today', () async {
    final today = SyncWindow.statsStart(now);
    final dataMark = now.subtract(const Duration(hours: 3));
    final next = SyncWindow.plan(
      coverage: SyncCoverage(
        hasData: true,
        types: {for (final code in SyncCoverage.measuredTypeCodes) code: null},
        cursors: {
          readinessScorePart: today.add(const Duration(seconds: 1)),
          readinessDataPart: dataMark,
        },
      ),
      now: now,
    );
    final client = band();

    await fetch(client, from: next);

    final asked = {for (final job in client.channelJobs) job.op: job.since};
    expect(asked[0x08]!.isBefore(today), isTrue);
    expect(
      asked[0x06],
      dataMark.subtract(const Duration(minutes: syncCoverageOverlapMinutes)),
    );
    expect(asked[0x0C], historyStart);
  });
}
