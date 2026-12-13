import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/services/strap/dump/strap_dump_service.dart';

class MockStrapDumpService extends Mock implements StrapDumpService {}

final DateTime dumpStart = DateTime.utc(2026, 12, 13, 9, 30);

DumpTypeRecord dumpType(
  String code, {
  DumpTypeOutcome outcome = DumpTypeOutcome.complete,
  int bytes = 1000,
  String? reason,
}) => DumpTypeRecord(
  code: code,
  label: 'type $code',
  outcome: outcome,
  bytes: bytes,
  reason: reason,
);

/// A finished dump: [complete] types read to the end, then the [cut] codes cut
/// short with some bytes kept.
DumpResult dumpResult({
  int complete = 3,
  List<String> cut = const [],
  DumpStop? stop,
  int totalBytes = 61000000,
  int zipBytes = 4100000,
  int? typesOffered,
}) => DumpResult(
  zipPath: '/private/dumps/helio_dump.zip',
  startedAt: dumpStart,
  endedAt: dumpStart.add(const Duration(minutes: 12)),
  types: [
    for (var i = 0; i < complete; i++)
      dumpType('0x${(0x10 + i).toRadixString(16)}'),
    for (final code in cut)
      dumpType(code, outcome: DumpTypeOutcome.truncated, reason: 'timedOut'),
  ],
  totalBytes: totalBytes,
  zipBytes: zipBytes,
  typesOffered: typesOffered,
  stop: stop,
);
