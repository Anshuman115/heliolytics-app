import 'package:heliolytics/strap/fetch/record_types.dart';
import 'package:heliolytics/sync/sync_coverage.dart';
import 'package:heliolytics/sync/sync_window_plan.dart';

/// Overlap when resuming from backend [dataThrough] (avoids boundary gaps).
const int syncCoverageOverlapMinutes = 60;

/// First strap sync backfills this many days when backend has no data.
/// After the first successful ingest, per-type server coverage controls the
/// fetch window and normal syncs remain incremental.
const int initialSyncBackfillDays = 20;

class SyncWindow {
  SyncWindow._();

  /// Plans how far back each record type is fetched. A null [coverage] means
  /// the server's coverage could not be read.
  static SyncWindowPlan plan({
    SyncCoverage? coverage,
    int? userBackfillDays,
    DateTime? now,
  }) {
    final clock = now ?? DateTime.now();
    if (coverage == null) {
      return _backfillAll(
        clock,
        'Fetch: coverage unavailable — backfill $initialSyncBackfillDays days',
      );
    }
    if (!coverage.hasData) {
      final days = userBackfillDays ?? initialSyncBackfillDays;
      return _backfillAll(
        clock,
        'Fetch: backend empty — first sync last $days days',
        days: days,
      );
    }
    return _fromPerType(coverage, clock);
  }

  static DateTime sinceForType(SyncWindowPlan plan, String typeCode) {
    return plan.perTypeSince[typeCode] ?? plan.anchorSince;
  }

  static SyncWindowPlan _fromPerType(SyncCoverage cov, DateTime clock) {
    final backfillSince = _backfillSince(clock);
    final perType = <String, DateTime>{};
    for (final type in productionRecordTypes) {
      // The server reports no coverage for raw-only types, so they always
      // take the full backfill window.
      final through = type.isMeasured ? cov.types[type.key] : null;
      perType[type.key] = through == null
          ? backfillSince
          : through.subtract(
              const Duration(minutes: syncCoverageOverlapMinutes),
            );
    }
    return SyncWindowPlan(
      anchorSince: _earliest(perType.values, clock),
      perTypeSince: perType,
      logLines: [
        'Fetch: per-type backend coverage (${cov.types.length} types)',
        ..._perTypeLogLines(perType),
      ],
      backendDataThrough: cov.dataThrough,
    );
  }

  static SyncWindowPlan _backfillAll(
    DateTime clock,
    String headline, {
    int? days,
  }) {
    final since = days == null
        ? _backfillSince(clock)
        : clock.subtract(Duration(days: days));
    final perType = {for (final c in productionFetchTypeCodes) c: since};
    return SyncWindowPlan(
      anchorSince: since,
      perTypeSince: perType,
      logLines: [headline, ..._perTypeLogLines(perType)],
    );
  }

  static DateTime _backfillSince(DateTime clock) =>
      clock.subtract(const Duration(days: initialSyncBackfillDays));

  static List<String> _perTypeLogLines(Map<String, DateTime> perType) {
    return perType.entries
        .map((e) => '  ${e.key}: fetch from ${e.value.toIso8601String()}')
        .toList();
  }

  static DateTime _earliest(Iterable<DateTime> values, DateTime clock) {
    var earliest = clock;
    for (final v in values) {
      if (v.isBefore(earliest)) earliest = v;
    }
    return earliest;
  }
}
