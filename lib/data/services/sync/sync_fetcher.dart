import 'dart:typed_data';

import 'package:heliolytics/data/services/strap/capabilities/strap_advertised_types.dart';
import 'package:heliolytics/data/services/strap/capabilities/strap_type_gate.dart';
import 'package:heliolytics/data/services/strap/fetch/activity_parser.dart';
import 'package:heliolytics/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/data/services/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/data/services/strap/fetch/channel_job.dart';
import 'package:heliolytics/data/services/sync/dump_entry.dart';
import 'package:heliolytics/data/services/sync/dump_status.dart';
import 'package:heliolytics/data/services/sync/session.dart';
import 'package:heliolytics/data/services/sync/session_catalog.dart';
import 'package:heliolytics/data/services/sync/sync_log.dart';
import 'package:heliolytics/data/services/sync/sync_payload.dart';
import 'package:heliolytics/data/services/sync/sync_trace.dart';
import 'package:heliolytics/data/services/sync/sync_window.dart';
import 'package:heliolytics/data/services/sync/sync_window_plan.dart';
import 'package:heliolytics/data/services/sync/workout_pair_fetcher.dart';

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
/// [onProgress] receives the finished count, the requested total, and
/// `typeFraction`: how far the type being read has moved through its window
/// (0 to 1, set at each round start and never going back), counted in the
/// same units as the finished count, so the workout pair, which counts as two
/// types, reports 0 to 2.
///
/// [onType] receives each type's key as the fetch reaches it, skipped types
/// included.
///
/// [onInterrupted] receives what was read up to the drop, the type being read
/// included, just before that exception is thrown. A sync discards it; the
/// data dump keeps it.
///
/// [trace] receives one fixed line per kind, never one per sample. The data
/// dump passes null.
///
/// [types] is the list to read, in order; null reads [productionRecordTypes],
/// which is all a sync reads. The data dump passes every table type and every
/// unknown advertised code. [plan] must hold a START for each of them.
Future<SyncPayload> fetchSession({
  required BandLinkPort client,
  required String? deviceMac,
  required SyncWindowPlan plan,
  List<StrapRecordType>? types,
  HealthConfigSnapshot? strapConfig,
  DateTime Function()? now,
  Duration? timeLimit = syncTimeLimit,
  void Function(int finished, int total, {double typeFraction})? onProgress,
  void Function(String typeKey)? onType,
  void Function(SyncPayload partial)? onInterrupted,
  SyncTrace? trace,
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

  final toRead = types ?? productionRecordTypes;
  bool isRequested(StrapRecordType type) =>
      shouldRequestType(type.code, bits: bits, advertised: advertised);
  var requestedTotal = 0;
  for (final type in toRead) {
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
  void reportProgress({double typeFraction = 0}) => onProgress?.call(
    finishedTypes,
    requestedTotal,
    typeFraction: typeFraction,
  );
  reportProgress();

  // Reports the share of [windowStart]..now the fetch cursor has covered.
  void Function(DateTime) cursorReporter(
    DateTime windowStart, {
    int weight = 1,
  }) {
    var furthest = 0.0;
    return (cursor) {
      final span = clock().difference(windowStart);
      if (span > Duration.zero) {
        final covered =
            (cursor.difference(windowStart).inMicroseconds /
                    span.inMicroseconds)
                .clamp(0.0, 1.0)
                .toDouble();
        if (covered > furthest) furthest = covered;
      }
      reportProgress(typeFraction: furthest * weight);
    };
  }

  // Fetch order; a pushed type is moved up to run next, or run again when it
  // was already fetched in this sync (ticket 122).
  final order = <StrapRecordType>[...toRead];
  final rerun = <int>{};

  void promotePushed(int next) {
    for (final code in client.takePushedTypes()) {
      final at = order.indexWhere((t) => t.code == code);
      if (at < 0) continue;
      final type = order[at];
      if (at >= next) {
        syncLog('• push for ${type.key}: fetching it next');
        order
          ..removeAt(at)
          ..insert(next, type);
        continue;
      }
      if (!rerun.add(code)) {
        syncLog('• push for ${type.key}: already fetched twice this sync');
        continue;
      }
      syncLog('• push for ${type.key}: fetching it again');
      final keys = [
        type.key,
        if (code == WorkoutPairFetcher.summaryCode)
          strapRecordKey(WorkoutPairFetcher.detailCode),
      ];
      for (final key in keys) {
        entries.removeWhere((e) => e.code == key);
        rawByCode.remove(key);
        incompleteTypes.remove(key);
      }
      requestedTotal += keys.length;
      order.insert(next, type);
    }
  }

  for (var i = 0; ; i++) {
    promotePushed(i);
    if (i >= order.length) break;
    final type = order[i];
    // 0x06 is fetched with 0x05 as one pair at one cursor.
    if (type.code == WorkoutPairFetcher.detailCode) continue;
    onType?.call(type.key);
    // The PAI channel job runs just before type 0x0D, each on its own cursor.
    if (type.code == 0x0D) {
      await _paiChannelJob(
        client,
        plan,
        entries,
        rawByCode,
        incompleteTypes,
        timeLeft(),
        trace,
        syncLog,
        clock,
      );
    }
    final since = switch (type.code) {
      0x2C => SyncWindow.statsStart(clock()),
      _ => SyncWindow.sinceForType(plan, type.key),
    };
    final skipReason = plan.skipTypes[type.key];
    if (skipReason != null) {
      syncLog('• ${type.key} skipped: $skipReason');
      trace?.kindSkipped(
        kind: type.key,
        reason: 'window_skip',
        from: since,
        to: clock(),
      );
      entries.add(_unfetched(type));
      continue;
    }
    // A gate skips only on a positive answer from the strap.
    if (!isRequested(type)) {
      syncLog('• ${type.key} skipped: strap does not offer it');
      trace?.kindSkipped(
        kind: type.key,
        reason: 'not_offered',
        from: since,
        to: clock(),
      );
      entries.add(_unfetched(type));
      if (type.code == WorkoutPairFetcher.summaryCode) {
        final detailType = strapRecordType(WorkoutPairFetcher.detailCode)!;
        entries.add(_unfetched(detailType));
      }
      continue;
    }
    // Type 0x42 runs only when the sleep module is version 2 or later.
    if (type.code == 0x42 && await client.moduleVersion(sleepEndpoint) < 2) {
      syncLog('• 0x42 skipped: sleep module version below 2');
      trace?.kindSkipped(
        kind: type.key,
        reason: 'module_version',
        from: since,
        to: clock(),
      );
      entries.add(_unfetched(type));
      continue;
    }
    final left = timeLeft();
    if (left <= Duration.zero) {
      syncLog('  ✗ ${type.key}: timed out');
      trace?.kindSkipped(
        kind: type.key,
        reason: 'time_limit',
        from: since,
        to: clock(),
      );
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
    final requestedAt = clock().toUtc();
    try {
      if (type.code == WorkoutPairFetcher.summaryCode) {
        final detailType = strapRecordType(WorkoutPairFetcher.detailCode)!;
        // Both types share one cursor from this ticket on, so the earlier
        // server mark is the only start that loses no workout.
        final pairSince = _earlier(
          SyncWindow.sinceForType(plan, type.key),
          SyncWindow.sinceForType(plan, detailType.key),
        );
        final job =
            await WorkoutPairFetcher(
              fetchExchange: client.fetchExchange,
              log: syncLog,
              now: clock,
            ).fetch(
              pairSince,
              deadline: overall ?? clock().add(typeTimeLimit),
              onCursor: cursorReporter(pairSince, weight: 2),
              markFloor: plan.workoutMarkFloor,
            );
        entries.addAll(_workoutEntries(job, type, detailType));
        // Both kinds share one exchange window and one job duration.
        trace?.kindDone(
          kind: type.key,
          from: pairSince,
          to: requestedAt,
          bytes: job.summaryRaw.length,
          elapsed: clock().difference(requestedAt),
          outcome: _workoutOutcome(job, job.summaryRaw.length),
          shared: true,
        );
        trace?.kindDone(
          kind: detailType.key,
          from: pairSince,
          to: requestedAt,
          bytes: job.detailRaw.length,
          elapsed: clock().difference(requestedAt),
          outcome: _workoutOutcome(job, job.detailRaw.length),
          shared: true,
          unmatched: job.unmatchedDetailPages,
        );
        // The shared workout mark goes on both entries, and only on a
        // complete pair (a confirmed-empty detail included). A partial or
        // failed pair carries neither, so the next sync re-reads it.
        if (job.pairComplete && job.cursor.isAfter(pairSince)) {
          _withPairCursor(entries, type, detailType, job.cursor);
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
          for (final rest in order.skip(i + 1)) {
            if (rest.code == WorkoutPairFetcher.detailCode) continue;
            trace?.kindSkipped(kind: rest.key, reason: 'fast_charge');
            entries.add(_unfetched(rest));
            incompleteTypes[rest.key] = TypeFetchOutcome.fastCharge;
          }
          break;
        }
        continue;
      }
      final fetched = type.code == _recoveryCode
          ? await _fetchRecoveryBlocks(
              client,
              since,
              timeLeft: timeLeft,
              now: clock,
              onCursor: cursorReporter(since),
              log: syncLog,
            )
          : await client.fetchCode(
              type.code,
              since,
              timeLeft: left,
              onCursor: cursorReporter(since),
            );
      if (fetched.outcome == TypeFetchOutcome.disconnected) {
        incompleteTypes[type.key] = fetched.outcome;
        trace?.kindDone(
          kind: type.key,
          from: since,
          to: requestedAt,
          bytes: fetched.raw.length,
          elapsed: clock().difference(requestedAt),
          outcome: 'failed',
        );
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
      trace?.kindDone(
        kind: type.key,
        from: since,
        to: requestedAt,
        bytes: entry.bytes,
        elapsed: clock().difference(requestedAt),
        outcome: _kindOutcome(entry, fetched.outcome),
      );
      entries.add(entry);
      if (fetched.outcome == TypeFetchOutcome.complete) {
        if (type.code == 0x2C) {
          _withCursorAt(entries, type, since);
        } else {
          _withCursor(
            entries,
            type,
            fetched.raw,
            fetched.roundSegments,
            clock(),
          );
        }
      }
      finishedTypes += 1;
      reportProgress();
      if (entry.status == DumpStatus.ok) rawByCode[type.key] = fetched.raw;
      if (fetched.outcome == TypeFetchOutcome.fastCharge) {
        for (final rest in order.skip(i + 1)) {
          trace?.kindSkipped(kind: rest.key, reason: 'fast_charge');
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
      trace?.kindDone(
        kind: type.key,
        from: since,
        to: requestedAt,
        bytes: 0,
        elapsed: clock().difference(requestedAt),
        outcome: 'failed',
      );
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

  await _readinessChannelJobs(
    client,
    plan,
    entries,
    rawByCode,
    timeLeft,
    trace,
    syncLog,
    clock,
    onType,
  );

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
  DateTime now,
) {
  if ((singleStartTypes.contains(type.code) &&
          !singleStartCursorTypes.contains(type.code)) ||
      keepCursorTypes.contains(type.code) ||
      raw.isEmpty ||
      segments.isEmpty) {
    return null;
  }
  // 0x46: each block starts with its u32 track start; the mark is the latest
  // one plus a second, capped at now.
  if (type.code == 0x46) return _recoveryCursor(raw, now);
  final last = segments.last;
  if (last.byteOffset < 0 || last.byteOffset > raw.length) return null;
  final time = ActivityParser.lastSampleTime(
    type,
    page: Uint8List.sublistView(raw, last.byteOffset),
    stream: () => raw,
    roundStart: last.roundStart,
  );
  if (time == null) return null;
  return SyncWindow.repairCursorOnWrite(
    time.add(nextStartAdvance(type.code)),
    now,
  );
}

const int _recoveryCode = 0x46;

/// The blocks of a 0x46 stream: each is a u32 track start, a u32 byte count
/// and that many one-second bpm bytes. [latest] is the newest track start and
/// [samples] the bpm bytes of every whole block. A block that claims more
/// bytes than the page holds ends the scan.
({DateTime? latest, int samples}) _scanRecoveryBlocks(Uint8List raw) {
  int u32(int offset) =>
      raw[offset] |
      (raw[offset + 1] << 8) |
      (raw[offset + 2] << 16) |
      (raw[offset + 3] << 24);
  DateTime? latest;
  var samples = 0;
  var offset = 0;
  while (offset + 8 <= raw.length) {
    final start = u32(offset);
    final count = u32(offset + 4);
    final end = offset + 8 + count;
    if (end > raw.length) break;
    samples += count;
    if (start >= 1577836800) {
      final at = DateTime.fromMillisecondsSinceEpoch(start * 1000, isUtc: true);
      if (latest == null || at.isAfter(latest)) latest = at;
    }
    offset = end;
  }
  return (latest: latest, samples: samples);
}

/// Latest block track start of a 0x46 stream, plus a second and capped at
/// [now].
DateTime? _recoveryCursor(Uint8List raw, DateTime now) {
  final latest = _scanRecoveryBlocks(raw).latest;
  if (latest == null) return null;
  final next = latest.add(const Duration(seconds: 1));
  return next.isAfter(now) ? now : next;
}

/// Reads 0x46 until the strap has no newer block. A START returns only the
/// oldest block at or after it, so each accepted exchange is followed by one
/// from the latest block start plus a second. The job stops on an empty
/// answer, when the next START would reach now, when it does not move past
/// the one just asked (a repeated block, which is not stored twice), or when
/// the sync time is spent. A failed or timed-out exchange ends it with the
/// blocks read so far and that outcome, so no mark goes with them.
Future<TypeFetchResult> _fetchRecoveryBlocks(
  BandLinkPort client,
  DateTime since, {
  required Duration Function() timeLeft,
  required DateTime Function() now,
  required void Function(DateTime cursor) onCursor,
  required void Function(String) log,
}) async {
  final raw = BytesBuilder();
  final segments = <SyncPageAnchor>[];
  DateTime? firstStart;
  int? firstExpected;
  var expected = 0;
  var outcome = TypeFetchOutcome.complete;
  var cursor = since;
  var pages = 0;
  while (true) {
    final left = timeLeft();
    if (left <= Duration.zero) {
      log('  0x46 stopped at the sync time limit');
      outcome = TypeFetchOutcome.timedOut;
      break;
    }
    final page = await client.fetchCode(
      _recoveryCode,
      cursor,
      timeLeft: left,
      onCursor: onCursor,
    );
    firstExpected ??= page.expected;
    if (page.outcome != TypeFetchOutcome.complete) {
      outcome = page.outcome;
    }
    if (page.raw.isEmpty) break;
    final next = _scanRecoveryBlocks(page.raw).latest?.add(_recoveryAdvance);
    final advances = next != null && next.isAfter(cursor);
    if (pages > 0 && !advances && outcome == TypeFetchOutcome.complete) {
      log('  0x46 block repeated, stopping');
      break;
    }
    final offset = raw.length;
    firstStart ??= page.roundStart;
    expected += page.expected > 0 ? page.expected : 0;
    segments.addAll([
      if (page.roundSegments.isEmpty && page.roundStart != null)
        SyncPageAnchor(byteOffset: offset, roundStart: page.roundStart!)
      else
        for (final segment in page.roundSegments)
          segment.withByteOffset(offset + segment.byteOffset),
    ]);
    raw.add(page.raw);
    pages++;
    if (outcome != TypeFetchOutcome.complete) break;
    if (!advances || !next.isBefore(now())) break;
    cursor = next;
  }
  return (
    raw: raw.toBytes(),
    expected: pages == 0 ? firstExpected ?? 0 : expected,
    outcome: outcome,
    roundStart: firstStart,
    roundSegments: segments,
  );
}

final Duration _recoveryAdvance = nextStartAdvance(_recoveryCode);

/// Puts one shared mark on both workout entries, so a 0x05 and 0x06 that
/// travel together always name the same START. A pair with a missing or
/// unusable side carries neither mark.
void _withPairCursor(
  List<DumpEntry> entries,
  StrapRecordType summary,
  StrapRecordType detail,
  DateTime cursor,
) {
  final at = [
    entries.lastIndexWhere((e) => e.code == summary.key),
    entries.lastIndexWhere((e) => e.code == detail.key),
  ];
  if (at.any((index) => index < 0)) return;
  for (final index in at) {
    final status = entries[index].status;
    if (status == DumpStatus.rejected || status == DumpStatus.unknown) return;
  }
  for (final index in at) {
    final e = entries[index];
    entries[index] = DumpEntry(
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
}

/// Puts the cursor on the entry just added for [type], replacing it.
void _withCursor(
  List<DumpEntry> entries,
  StrapRecordType type,
  Uint8List raw,
  List<SyncPageAnchor> segments,
  DateTime now,
) {
  final cursor = nextCursorFor(type, raw, segments, now);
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

/// Puts [cursor] on the entry just added for [type]. Used by 0x2C, whose mark
/// is the START of its once-a-day fetch, kept even when it returned nothing.
void _withCursorAt(
  List<DumpEntry> entries,
  StrapRecordType type,
  DateTime cursor,
) {
  final at = entries.lastIndexWhere((e) => e.code == type.key);
  final e = entries[at];
  if (e.status == DumpStatus.rejected || e.status == DumpStatus.unknown) return;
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

/// Runs the PAI channel job when the PAI module is version 5 or later. The
/// reply (header and records) goes up as the job's part; the cursor is the
/// latest record time + 1 s, only when records came back (ticket 122).
Future<void> _paiChannelJob(
  BandLinkPort client,
  SyncWindowPlan plan,
  List<DumpEntry> entries,
  Map<String, Uint8List> rawByCode,
  Map<String, TypeFetchOutcome> incompleteTypes,
  Duration left,
  SyncTrace? trace,
  void Function(String) log,
  DateTime Function() now,
) async {
  const part = paiChannelJobPart;
  final since = plan.perJobSince[part] ?? historyStart;
  final startedAt = now();
  entries.removeWhere((e) => e.code == part);
  rawByCode.remove(part);
  incompleteTypes.remove(part);
  final version = await client.moduleVersion(paiEndpoint);
  if (version < 5) {
    log('• $part skipped: PAI module version $version');
    trace?.kindSkipped(
      kind: part,
      reason: 'module_version',
      from: since,
      to: now(),
    );
    return;
  }
  if (left <= Duration.zero) {
    log('  ✗ $part: timed out');
    trace?.kindSkipped(
      kind: part,
      reason: 'time_limit',
      from: since,
      to: now(),
    );
    incompleteTypes[part] = TypeFetchOutcome.timedOut;
    return;
  }
  log('Fetching $part (PAI channel job) ...');
  final requestedAt = now().toUtc();
  final result = await client.runChannelJob(paiEndpoint, paiJobOp, since);
  if (result.outcome == TypeFetchOutcome.disconnected) {
    trace?.kindDone(
      kind: part,
      from: since,
      to: requestedAt,
      bytes: 0,
      elapsed: now().difference(startedAt),
      outcome: 'failed',
    );
    throw const BandLinkDisconnectedException();
  }
  if (result.outcome != TypeFetchOutcome.complete) {
    log('  ✗ $part: ${result.outcome.name}');
    trace?.kindDone(
      kind: part,
      from: since,
      to: requestedAt,
      bytes: 0,
      elapsed: now().difference(startedAt),
      outcome: result.outcome == TypeFetchOutcome.timedOut
          ? 'timed_out'
          : 'failed',
    );
    incompleteTypes[part] = result.outcome;
    entries.add(
      const DumpEntry(
        code: part,
        status: DumpStatus.unknown,
        samples: 0,
        bytes: 0,
      ),
    );
    return;
  }
  final reply = ChannelReply.parse(result.reply, paiJobOp);
  if (reply == null || !reply.hasRecords) {
    log('  — $part: empty (status ${reply?.status})');
    trace?.kindDone(
      kind: part,
      from: since,
      to: requestedAt,
      bytes: 0,
      elapsed: now().difference(startedAt),
      outcome: 'empty',
    );
    entries.add(
      const DumpEntry(
        code: part,
        status: DumpStatus.empty,
        samples: 0,
        bytes: 0,
      ),
    );
    return;
  }
  final last = ActivityParser.lastPaiRecordTime(reply.records);
  log('  ✓ $part: ${reply.raw.length} bytes');
  trace?.kindDone(
    kind: part,
    from: since,
    to: requestedAt,
    bytes: reply.raw.length,
    elapsed: now().difference(startedAt),
    outcome: 'complete',
  );
  rawByCode[part] = reply.raw;
  entries.add(
    DumpEntry(
      code: part,
      status: DumpStatus.ok,
      samples: reply.raw.length ~/ 4,
      bytes: reply.raw.length,
      file: '${part}_raw.bin',
      cursor: last?.add(const Duration(seconds: 1)),
    ),
  );
}

/// Runs the readiness channel jobs after every record type, so a slow or silent
/// module holds back no other read. Nothing here fails the sync: a job without
/// a reply uploads nothing and keeps its cursor, and after a silent or lost
/// link the remaining jobs wait for the next sync.
Future<void> _readinessChannelJobs(
  BandLinkPort client,
  SyncWindowPlan plan,
  List<DumpEntry> entries,
  Map<String, Uint8List> rawByCode,
  Duration Function() timeLeft,
  SyncTrace? trace,
  void Function(String) log,
  DateTime Function() now,
  void Function(String typeKey)? onType,
) async {
  if (!client.offersEndpoint(readinessEndpoint)) {
    log('• readiness skipped: strap does not offer it');
    for (final part in const [
      readinessScorePart,
      readinessStressPart,
      readinessDataPart,
    ]) {
      onType?.call(part);
      trace?.kindSkipped(kind: part, reason: 'not_offered');
    }
    return;
  }
  final version = await client.moduleVersion(readinessEndpoint);
  for (final (op, part, recordLength) in const [
    (readinessScoreOp, readinessScorePart, 44),
    (readinessStressOp, readinessStressPart, 14),
    (readinessDataOp, readinessDataPart, null),
  ]) {
    onType?.call(part);
    var since = plan.perJobSince[part] ?? historyStart;
    // The strap holds only its newest score and rewrites it during the day, so
    // no stored cursor may put the request past it.
    if (op == readinessScoreOp) {
      since = _earlier(
        since,
        SyncWindow.statsStart(now()).subtract(const Duration(days: 1)),
      );
    }
    if (op == readinessStressOp && version < 3) {
      log('• $part skipped: readiness module version $version');
      trace?.kindSkipped(kind: part, reason: 'module_version');
      continue;
    }
    if (timeLeft() <= Duration.zero) {
      log('  ✗ $part: timed out');
      trace?.kindSkipped(kind: part, reason: 'time_limit');
      continue;
    }
    log('Fetching $part (readiness channel job) ...');
    final requestedAt = now().toUtc();
    final ChannelJobResult result;
    try {
      result = await client.runChannelJob(readinessEndpoint, op, since);
    } on BandLinkDisconnectedException {
      log('  ✗ $part: disconnected');
      return;
    }
    void traceDone(String outcome, int bytes) => trace?.kindDone(
      kind: part,
      from: since,
      to: requestedAt,
      bytes: bytes,
      elapsed: now().difference(requestedAt),
      outcome: outcome,
    );
    if (result.outcome != TypeFetchOutcome.complete) {
      log('  ✗ $part: ${result.outcome.name}');
      traceDone(
        result.outcome == TypeFetchOutcome.timedOut ? 'timed_out' : 'failed',
        0,
      );
      entries.add(
        DumpEntry(
          code: part,
          status: DumpStatus.unknown,
          samples: 0,
          bytes: 0,
        ),
      );
      if (result.outcome == TypeFetchOutcome.malformed) continue;
      return;
    }
    final reply = ChannelReply.parse(result.reply, op)!;
    final latest = reply.latestRecordTime(recordLength);
    log(
      '  ✓ $part: status ${reply.status}, ${reply.raw.length} bytes'
      '${latest == null ? '' : ', newest ${latest.toIso8601String()}'}',
    );
    traceDone(latest == null ? 'empty' : 'complete', reply.raw.length);
    // The header goes up even with no records; only a record moves the cursor.
    rawByCode[part] = reply.raw;
    entries.add(
      DumpEntry(
        code: part,
        status: DumpStatus.ok,
        samples: reply.raw.length ~/ 4,
        bytes: reply.raw.length,
        file: '${part}_raw.bin',
        cursor: latest == null
            ? null
            : SyncWindow.repairCursorOnWrite(
                latest.add(const Duration(seconds: 1)),
                now(),
              ),
      ),
    );
  }
}

String _kindOutcome(DumpEntry entry, TypeFetchOutcome outcome) {
  if (outcome == TypeFetchOutcome.disconnected) return 'failed';
  if (outcome == TypeFetchOutcome.timedOut) return 'timed_out';
  if (entry.status == DumpStatus.rejected) return 'rejected';
  if (entry.status == DumpStatus.empty) return 'empty';
  if (entry.status == DumpStatus.unknown) return 'failed';
  if (outcome != TypeFetchOutcome.complete) return 'incomplete';
  return 'complete';
}

String _workoutOutcome(WorkoutPairFetchResult job, int bytes) {
  if (job.failed) return 'failed';
  if (job.incomplete == TypeFetchOutcome.timedOut) return 'timed_out';
  if (job.incomplete != null) return 'incomplete';
  return bytes == 0 ? 'empty' : 'complete';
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
  // kept so catalog.json values do not change. 0x46 counts the bpm bytes of
  // its blocks instead.
  samples: type.code == _recoveryCode
      ? _scanRecoveryBlocks(raw).samples
      : raw.length ~/ 4,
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
