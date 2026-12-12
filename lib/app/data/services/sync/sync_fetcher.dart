import 'dart:typed_data';

import 'package:heliolytics/app/data/services/strap/capabilities/strap_advertised_types.dart';
import 'package:heliolytics/app/data/services/strap/capabilities/strap_type_gate.dart';
import 'package:heliolytics/app/data/services/strap/fetch/activity_parser.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/services/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/app/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/sync/dump_entry.dart';
import 'package:heliolytics/app/data/services/sync/dump_status.dart';
import 'package:heliolytics/app/data/services/sync/session.dart';
import 'package:heliolytics/app/data/services/sync/session_catalog.dart';
import 'package:heliolytics/app/data/services/sync/sync_log.dart';
import 'package:heliolytics/app/data/services/sync/sync_payload.dart';
import 'package:heliolytics/app/data/services/sync/sync_window.dart';
import 'package:heliolytics/app/data/services/sync/sync_window_plan.dart';
import 'package:heliolytics/app/data/services/sync/workout_pair_fetcher.dart';

/// One strap sync stops at this limit; types not reached are reported
/// incomplete (ticket 123).
const Duration syncTimeLimit = Duration(minutes: 30);

/// The longest one type may take when the run has no overall limit. It only
/// stops a type that never finishes from holding the strap; a transfer that
/// keeps receiving pages ends long before it.
const Duration typeTimeLimit = Duration(hours: 2);

/// Fetches every production record type over a connected [client] and returns
/// the finished session in memory. Throws [BandLinkDisconnectedException] when
/// the strap drops mid-fetch; any other per-type failure is recorded in the
/// catalog and the fetch continues.
///
/// The whole fetch stops at [timeLimit]; null sets no overall limit, so every
/// type is read to its end (each type still gets [typeTimeLimit]). A sync keeps
/// the default of [syncTimeLimit].
///
/// [onInterrupted] receives what was read up to the drop, the type being read
/// included, just before that exception is thrown. A sync discards it; the
/// data dump keeps it.
Future<SyncPayload> fetchSession({
  required BandLinkPort client,
  required String? deviceMac,
  required SyncWindowPlan plan,
  HealthConfigSnapshot? strapConfig,
  DateTime Function()? now,
  Duration? timeLimit = syncTimeLimit,
  void Function(int finished, int total)? onProgress,
  void Function(SyncPayload partial)? onInterrupted,
}) async {
  final clock = now ?? DateTime.now;
  final overall = timeLimit == null ? null : clock().add(timeLimit);
  Duration timeLeft() =>
      overall == null ? typeTimeLimit : overall.difference(clock());
  final startedAt = clock().toUtc();
  final entries = <DumpEntry>[];
  final rawByCode = <String, Uint8List>{};
  final incompleteTypes = <String, TypeFetchOutcome>{};

  StrapAdvertisedTypes? advertised;
  try {
    advertised = await client.readAdvertisedTypes();
  } catch (_) {
    advertised = null;
  }
  final bits = client.featureBits;
  syncLog(
    advertised == null
        ? '• advertised types unknown; requesting every type'
        : '• advertised types: ${advertised.types.map(_hexCode).join(' ')}',
  );
  syncLog(
    bits == null
        ? '• feature bits unknown; requesting every type'
        : '✓ feature bits: version ${bits.version}',
  );

  bool isRequested(StrapRecordType type) =>
      shouldRequestType(type.code, bits: bits, advertised: advertised);
  var requestedTotal = 0;
  for (final type in productionRecordTypes) {
    if (type.code == WorkoutPairFetcher.detailCode) continue;
    if (!isRequested(type)) continue;
    requestedTotal += type.code == WorkoutPairFetcher.summaryCode ? 2 : 1;
  }
  SyncPayload buildPayload() => SyncPayload(
    session: Session(
      sessionId: startedAt.microsecondsSinceEpoch.toString(),
      startedAt: startedAt,
      endedAt: clock().toUtc(),
      deviceMac: deviceMac,
      batteryPercent: client.batteryPercent,
    ),
    catalog: SessionCatalog(
      chunked: List.unmodifiable(entries),
      strapConfig: strapConfig,
    ),
    rawByCode: Map.unmodifiable(rawByCode),
    incompleteTypes: Map.unmodifiable(incompleteTypes),
    probe: List.unmodifiable(client.probeEntries),
  );

  var finishedTypes = 0;
  void reportProgress() => onProgress?.call(finishedTypes, requestedTotal);
  reportProgress();

  for (var i = 0; i < productionRecordTypes.length; i++) {
    final type = productionRecordTypes[i];
    // 0x06 is fetched with 0x05 as one pair at one cursor.
    if (type.code == WorkoutPairFetcher.detailCode) continue;
    // A gate skips only on a positive answer from the strap.
    if (!isRequested(type)) {
      syncLog('• ${type.key} skipped: strap does not offer it');
      entries.add(_unfetched(type));
      if (type.code == WorkoutPairFetcher.summaryCode) {
        final detailType = strapRecordType(WorkoutPairFetcher.detailCode)!;
        entries.add(_unfetched(detailType));
      }
      continue;
    }
    final left = timeLeft();
    if (left <= Duration.zero) {
      syncLog('  ✗ ${type.key}: timed out');
      entries.add(_unfetched(type));
      incompleteTypes[type.key] = TypeFetchOutcome.timedOut;
      if (type.code == WorkoutPairFetcher.summaryCode) {
        final detailType = strapRecordType(WorkoutPairFetcher.detailCode)!;
        entries.add(_unfetched(detailType));
        incompleteTypes[detailType.key] = TypeFetchOutcome.timedOut;
      }
      continue;
    }
    syncLog('Fetching ${type.key} (${type.label}) ...');
    try {
      if (type.code == WorkoutPairFetcher.summaryCode) {
        final detailType = strapRecordType(WorkoutPairFetcher.detailCode)!;
        final job =
            await WorkoutPairFetcher(
              fetchExchange: client.fetchExchange,
              log: syncLog,
              now: clock,
            ).fetch(
              // Both types share one cursor from this ticket on, so the earlier
              // server mark is the only start that loses no workout.
              _earlier(
                SyncWindow.sinceForType(plan, type.key),
                SyncWindow.sinceForType(plan, detailType.key),
              ),
              deadline: overall ?? clock().add(typeTimeLimit),
            );
        entries.addAll(_workoutEntries(job, type, detailType));
        if (!job.failed && job.incomplete == null) {
          _withCursor(entries, type, job.summaryRaw, job.summarySegments);
          _withCursor(entries, detailType, job.detailRaw, job.detailSegments);
        }
        if (!job.failed && job.summaryRaw.isNotEmpty) {
          rawByCode[type.key] = job.summaryRaw;
        }
        if (!job.failed && job.detailRaw.isNotEmpty) {
          rawByCode[detailType.key] = job.detailRaw;
        }
        if (job.failed) {
          incompleteTypes[type.key] = job.outcome;
          incompleteTypes[detailType.key] = job.outcome;
        } else if (job.incomplete != null) {
          incompleteTypes[type.key] = job.incomplete!;
          incompleteTypes[detailType.key] = job.incomplete!;
        }
        if (job.outcome == TypeFetchOutcome.disconnected) {
          throw const BandLinkDisconnectedException();
        }
        finishedTypes += 2;
        reportProgress();
        if (job.outcome == TypeFetchOutcome.fastCharge) {
          for (final rest in productionRecordTypes.skip(i + 1)) {
            if (rest.code == WorkoutPairFetcher.detailCode) continue;
            entries.add(_unfetched(rest));
            incompleteTypes[rest.key] = TypeFetchOutcome.fastCharge;
          }
          break;
        }
        continue;
      }
      final fetched = await client.fetchCode(
        type.code,
        SyncWindow.sinceForType(plan, type.key),
        timeLeft: left,
      );
      if (fetched.outcome == TypeFetchOutcome.disconnected) {
        incompleteTypes[type.key] = fetched.outcome;
        entries.add(
          fetched.raw.isEmpty ? _unfetched(type) : _okEntry(type, fetched),
        );
        if (fetched.raw.isNotEmpty) rawByCode[type.key] = fetched.raw;
        throw const BandLinkDisconnectedException();
      }
      final entry = _entryFor(type, fetched);
      if (fetched.outcome != TypeFetchOutcome.complete) {
        incompleteTypes[type.key] = fetched.outcome;
      }
      entries.add(entry);
      if (fetched.outcome == TypeFetchOutcome.complete) {
        _withCursor(entries, type, fetched.raw, fetched.roundSegments);
      }
      finishedTypes += 1;
      reportProgress();
      if (entry.status == DumpStatus.ok) rawByCode[type.key] = fetched.raw;
      if (fetched.outcome == TypeFetchOutcome.fastCharge) {
        for (final rest in productionRecordTypes.skip(i + 1)) {
          entries.add(_unfetched(rest));
          incompleteTypes[rest.key] = TypeFetchOutcome.fastCharge;
        }
        break;
      }
    } on BandLinkDisconnectedException {
      onInterrupted?.call(buildPayload());
      rethrow;
    } catch (e) {
      syncLog('  ✗ ${type.key}: ERROR — $e');
      entries.add(_unfetched(type));
      incompleteTypes[type.key] = TypeFetchOutcome.failed;
      if (type.code == WorkoutPairFetcher.summaryCode) {
        final detailType = strapRecordType(WorkoutPairFetcher.detailCode)!;
        entries.add(_unfetched(detailType));
        incompleteTypes[detailType.key] = TypeFetchOutcome.failed;
      }
      finishedTypes += type.code == WorkoutPairFetcher.summaryCode ? 2 : 1;
      reportProgress();
    }
  }

  int count(DumpStatus status) =>
      entries.where((entry) => entry.status == status).length;
  syncLog(
    '═══ DONE ═══  ${count(DumpStatus.ok)} ok  '
    '${count(DumpStatus.empty)} empty  ${count(DumpStatus.rejected)} rejected',
  );

  return buildPayload();
}

/// The START the next sync takes for [type] after a complete transfer of
/// [raw]: the last record of the last page plus the type's step (ticket 123).
/// Null for single-START and keep-cursor types, and when no record time can
/// be read.
DateTime? nextCursorFor(
  StrapRecordType type,
  Uint8List raw,
  List<SyncPageAnchor> segments,
) {
  if ((singleStartTypes.contains(type.code) && type.code != 0x3B) ||
      keepCursorTypes.contains(type.code) ||
      raw.isEmpty ||
      segments.isEmpty) {
    return null;
  }
  final last = segments.last;
  if (last.byteOffset < 0 || last.byteOffset > raw.length) return null;
  final time = ActivityParser.lastSampleTime(
    type,
    page: Uint8List.sublistView(raw, last.byteOffset),
    stream: () => raw,
    roundStart: last.roundStart,
  );
  return time?.add(nextStartAdvance(type.code));
}

/// Puts the cursor on the entry just added for [type], replacing it.
void _withCursor(
  List<DumpEntry> entries,
  StrapRecordType type,
  Uint8List raw,
  List<SyncPageAnchor> segments,
) {
  final cursor = nextCursorFor(type, raw, segments);
  if (cursor == null) return;
  final at = entries.lastIndexWhere((e) => e.code == type.key);
  final e = entries[at];
  if (e.status != DumpStatus.ok) return;
  entries[at] = DumpEntry(
    code: e.code,
    status: e.status,
    samples: e.samples,
    bytes: e.bytes,
    file: e.file,
    roundStart: e.roundStart,
    roundSegments: e.roundSegments,
    cursor: cursor,
  );
}

DumpEntry _entryFor(StrapRecordType type, TypeFetchResult fetched) {
  final raw = fetched.raw;
  switch (fetched.outcome) {
    case TypeFetchOutcome.disconnected:
      return _unfetched(type);
    case TypeFetchOutcome.timedOut:
      syncLog('  ✗ ${type.key}: timed out');
      return _unfetched(type);
    case TypeFetchOutcome.complete:
      break;
    case TypeFetchOutcome.refused:
    case TypeFetchOutcome.malformed:
    case TypeFetchOutcome.badPage:
    case TypeFetchOutcome.cyclic:
    case TypeFetchOutcome.fastCharge:
    case TypeFetchOutcome.writeFailed:
    case TypeFetchOutcome.failed:
      if (raw.isEmpty) {
        syncLog('  ✗ ${type.key}: ${fetched.outcome.name}');
        final refusal =
            fetched.outcome == TypeFetchOutcome.refused ||
            fetched.outcome == TypeFetchOutcome.malformed;
        return refusal
            ? _entry(type, fetched, DumpStatus.rejected)
            : _unfetched(type);
      }
      syncLog(
        '  ⚠ ${type.key}: incomplete (${fetched.outcome.name}), '
        '${raw.length} bytes kept',
      );
      return _okEntry(type, fetched);
  }
  final DumpStatus status;
  if (raw.isNotEmpty) {
    status = DumpStatus.ok;
    syncLog('  ✓ ${type.key}: ${raw.length} bytes');
  } else if (fetched.expected < 0) {
    status = DumpStatus.rejected;
    syncLog('  — ${type.key}: rejected');
  } else {
    status = DumpStatus.empty;
    syncLog('  — ${type.key}: empty');
  }
  return _entry(type, fetched, status);
}

DumpEntry _okEntry(StrapRecordType type, TypeFetchResult fetched) =>
    _entry(type, fetched, DumpStatus.ok);

DumpEntry _entry(
  StrapRecordType type,
  TypeFetchResult fetched,
  DumpStatus status,
) => _rawEntry(
  type,
  fetched.raw,
  status,
  fetched.roundStart,
  fetched.roundSegments,
);

DumpEntry _rawEntry(
  StrapRecordType type,
  Uint8List raw,
  DumpStatus status,
  DateTime? roundStart,
  List<SyncPageAnchor> roundSegments,
) => DumpEntry(
  code: type.key,
  status: status,
  // Catalog `samples` has always been bytes / 4 whatever the record size;
  // kept so catalog.json values do not change.
  samples: raw.length ~/ 4,
  bytes: raw.length,
  file: type.rawFileName,
  roundStart: roundStart,
  roundSegments: roundSegments,
);

/// Catalog entries for the workout job, in fetch order. A failed exchange
/// stores nothing from its run: the type that failed reports why, and the
/// other type stays unknown.
List<DumpEntry> _workoutEntries(
  WorkoutPairFetchResult job,
  StrapRecordType summary,
  StrapRecordType detail,
) {
  if (job.failedStep == WorkoutPairStep.summary) {
    return [_failedExchangeEntry(summary, job.outcome), _unfetched(detail)];
  }
  if (job.failedStep == WorkoutPairStep.detail) {
    return [_unfetched(summary), _failedExchangeEntry(detail, job.outcome)];
  }
  return [
    _rawEntry(
      summary,
      job.summaryRaw,
      job.summaryRaw.isEmpty ? DumpStatus.empty : DumpStatus.ok,
      job.summaryRoundStart,
      job.summarySegments,
    ),
    _rawEntry(
      detail,
      job.detailRaw,
      job.detailRaw.isEmpty ? DumpStatus.empty : DumpStatus.ok,
      job.detailRoundStart,
      job.detailSegments,
    ),
  ];
}

DumpEntry _failedExchangeEntry(
  StrapRecordType type,
  TypeFetchOutcome outcome,
) => _entryFor(type, (
  raw: Uint8List(0),
  expected: -1,
  outcome: outcome,
  roundStart: null,
  roundSegments: const <SyncPageAnchor>[],
));

DateTime _earlier(DateTime a, DateTime b) => a.isBefore(b) ? a : b;

String _hexCode(int code) => '0x${code.toRadixString(16).padLeft(2, '0')}';

DumpEntry _unfetched(StrapRecordType type) =>
    DumpEntry(code: type.key, status: DumpStatus.unknown, samples: 0, bytes: 0);
