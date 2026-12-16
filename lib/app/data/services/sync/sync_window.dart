import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/models/sync_coverage.dart';
import 'package:heliolytics/app/data/services/sync/sync_window_plan.dart';

/// Re-fetched before each type's server coverage mark, so boundary samples
/// are never missed.
const int syncCoverageOverlapMinutes = 60;

/// The first START for a type the server holds nothing for: older than any
/// strap record we expect (ticket 123).
final DateTime historyStart = DateTime(2024, 1, 1);

/// Used only when the server's coverage cannot be read, so a failed read
/// never starts a full backfill.
const int initialSyncBackfillDays = 20;

class SyncWindow {
  SyncWindow._();

  /// Plans how far back each record type is fetched. A null [coverage] means
  /// the server's coverage could not be read. [typeKeys] widens the types a
  /// first-sync plan (empty backend) covers; the data dump uses it to read
  /// types a sync never fetches. Null covers [productionFetchTypeCodes].
  static SyncWindowPlan plan({
    SyncCoverage? coverage,
    DateTime? now,
    List<String> jobParts = channelJobParts,
    List<String>? typeKeys,
  }) {
    final clock = now ?? DateTime.now();
    if (coverage == null) {
      return _backfillAll(
        clock,
        'Fetch: coverage unavailable — backfill $initialSyncBackfillDays days',
        jobParts,
      );
    }
    if (!coverage.hasData) {
      return _backfillAll(
        clock,
        'Fetch: backend empty - first sync from 2024-01-01',
        jobParts,
        since: historyStart,
        typeKeys: typeKeys,
      );
    }
    return _fromPerType(coverage, jobParts, clock);
  }

  static DateTime sinceForType(SyncWindowPlan plan, String typeCode) {
    return plan.perTypeSince[typeCode]!;
  }

  /// First START of the channel job [part]; see [channelJobPartName].
  static DateTime sinceForJob(SyncWindowPlan plan, String part) {
    return plan.perJobSince[part]!;
  }

  /// Stored cursors below 2014-01-01 00:00 UTC+08:00 are clamped to it; a
  /// stored cursor more than one hour ahead of [now] is repaired to [now]
  /// minus 48 hours, never past now.
  static DateTime _repairCursorOnRead(DateTime cursor, DateTime now) {
    var repaired = cursor;
    if (repaired.millisecondsSinceEpoch ~/ 1000 < _minCursorEpochSeconds) {
      repaired = DateTime.fromMillisecondsSinceEpoch(
        _minCursorEpochSeconds * 1000,
        isUtc: true,
      );
    }
    if (repaired.isAfter(now.add(_maxCursorAhead))) {
      final back = now.subtract(_cursorRepairBack);
      repaired = back.isAfter(now) ? now : back;
    }
    if (repaired.millisecondsSinceEpoch ~/ 1000 < _minCursorEpochSeconds) {
      repaired = DateTime.fromMillisecondsSinceEpoch(
        _minCursorEpochSeconds * 1000,
        isUtc: true,
      );
    }
    return repaired;
  }

  /// On write, a cursor more than one hour ahead of [now] becomes [now].
  static DateTime repairCursorOnWrite(DateTime cursor, DateTime now) =>
      cursor.isAfter(now.add(_maxCursorAhead)) ? now : cursor;

  static const int _minCursorEpochSeconds = 1388505600;
  static const Duration _maxCursorAhead = Duration(hours: 1);
  static const Duration _cursorRepairBack = Duration(hours: 48);

  static SyncWindowPlan _fromPerType(
    SyncCoverage cov,
    List<String> jobParts,
    DateTime clock,
  ) {
    final perType = <String, DateTime>{};
    const overlap = Duration(minutes: syncCoverageOverlapMinutes);
    final skip = <String, String>{};
    for (final type in productionRecordTypes) {
      // A measured type resumes from its coverage mark, a raw-only type and
      // 0x46 from the server's `cursors` (ticket 126). No row: the first-sync
      // floor.
      final stored = cov.markFor(type.key);
      final row = stored == null ? null : _repairCursorOnRead(stored, clock);
      perType[type.key] = switch (type.code) {
        // Daily types: the first START is local midnight of the cursor's day
        // (ticket 116). 0x3D without a row of its own takes the 0x01 row's day.
        0x3A => _localMidnight(row),
        0x3D => _localMidnight(row ?? cov.markFor(strapRecordKey(0x01))),
        0x3B => _effectStart(row, clock),
        // 0x42: cursor - 1 s; none stored: the phone keeps no activity
        // minutes, so now (ticket 122).
        0x42 => row?.subtract(const Duration(seconds: 1)) ?? clock,
        // 0x2C: START = local midnight of today, once per local day.
        0x2C => statsStart(clock),
        // 0x4A: cursor - 1 s; 0x27: cursor + 1 s (ticket 117).
        0x4A => row?.subtract(const Duration(seconds: 1)) ?? historyStart,
        0x27 => row?.add(const Duration(seconds: 1)) ?? historyStart,
        _ =>
          row == null
              ? historyStart
              : row.subtract(_overlapFor(type.code, overlap)),
      };
    }
    // 0x39 reads 0x38's cursor and writes none.
    perType[strapRecordKey(0x39)] = perType[strapRecordKey(0x38)]!;
    final storedDay = cov.markFor(strapRecordKey(0x2C));
    final dayRow = storedDay == null
        ? null
        : _repairCursorOnRead(storedDay, clock).toLocal();
    final today = clock.toLocal();
    if (dayRow != null &&
        dayRow.year == today.year &&
        dayRow.month == today.month &&
        dayRow.day == today.day) {
      skip[strapRecordKey(0x2C)] = 'already fetched today';
    }
    final perJob = {
      for (final part in jobParts)
        part: switch (cov.cursors[part]) {
          null => historyStart,
          final row => _repairCursorOnRead(row, clock).subtract(overlap),
        },
    };
    return SyncWindowPlan(
      perTypeSince: perType,
      perJobSince: perJob,
      skipTypes: skip,
      logLines: [
        'Fetch: backend coverage (${cov.types.length} types, '
            '${cov.cursors.length} cursors)',
        ..._perTypeLogLines({...perType, ...perJob}),
      ],
      backendDataThrough: cov.dataThrough,
    );
  }

  /// 0x3B: the stored cursor; one month back when it lies in the future; never
  /// later than 12 hours before now (ticket 118).
  static DateTime _effectStart(DateTime? cursor, DateTime clock) {
    if (cursor == null) return historyStart;
    var start = cursor;
    if (start.isAfter(clock)) {
      start = clock.isUtc
          ? DateTime.utc(clock.year, clock.month - 1, clock.day)
          : DateTime(clock.year, clock.month - 1, clock.day);
    }
    final floor = clock.subtract(const Duration(hours: 12));
    return start.isAfter(floor) ? floor : start;
  }

  /// The START of the device statistics (0x2C): local midnight of [now]'s
  /// day. A START of now returns nothing, because the strap writes the day's
  /// statistics record earlier in the day (owner device sync 2026-12-13).
  static DateTime statsStart(DateTime now) {
    final local = now.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  static DateTime _localMidnight(DateTime? cursor) {
    if (cursor == null) return historyStart;
    final local = cursor.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  /// Types fetched once per sync keep their cursor as stored; every other
  /// type re-reads the overlap before it.
  static Duration _overlapFor(int code, Duration overlap) =>
      keepCursorTypes.contains(code) ? Duration.zero : overlap;

  static SyncWindowPlan _backfillAll(
    DateTime clock,
    String headline,
    List<String> jobParts, {
    DateTime? since,
    List<String>? typeKeys,
  }) {
    final start = since ?? _backfillSince(clock);
    final perType = {
      for (final c in typeKeys ?? productionFetchTypeCodes) c: start,
    };
    final perJob = {for (final part in jobParts) part: start};
    return SyncWindowPlan(
      perTypeSince: perType,
      perJobSince: perJob,
      logLines: [
        headline,
        ..._perTypeLogLines({...perType, ...perJob}),
      ],
    );
  }

  static DateTime _backfillSince(DateTime clock) =>
      clock.subtract(const Duration(days: initialSyncBackfillDays));

  static List<String> _perTypeLogLines(Map<String, DateTime> perType) {
    return perType.entries
        .map((e) => '  ${e.key}: fetch from ${e.value.toIso8601String()}')
        .toList();
  }
}
