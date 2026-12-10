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
  /// the server's coverage could not be read.
  static SyncWindowPlan plan({SyncCoverage? coverage, DateTime? now}) {
    final clock = now ?? DateTime.now();
    if (coverage == null) {
      return _backfillAll(
        clock,
        'Fetch: coverage unavailable — backfill $initialSyncBackfillDays days',
      );
    }
    if (!coverage.hasData) {
      return _backfillAll(
        clock,
        'Fetch: backend empty - first sync from 2024-01-01',
        since: historyStart,
      );
    }
    return _fromPerType(coverage);
  }

  static DateTime sinceForType(SyncWindowPlan plan, String typeCode) {
    return plan.perTypeSince[typeCode]!;
  }

  static SyncWindowPlan _fromPerType(SyncCoverage cov) {
    final perType = <String, DateTime>{};
    const overlap = Duration(minutes: syncCoverageOverlapMinutes);
    final latest = cov.dataThrough?.subtract(overlap);
    for (final type in productionRecordTypes) {
      // The server reports no coverage for raw-only types. Until each type has
      // its own stored cursor (ticket 126) they resume from the server's
      // latest data, so they are not fetched from the history floor on every
      // sync. A measured type with no coverage starts at the history floor.
      if (!type.isMeasured) {
        perType[type.key] = latest ?? historyStart;
        continue;
      }
      final through = cov.types[type.key];
      perType[type.key] = through == null
          ? historyStart
          : through.subtract(overlap);
    }
    return SyncWindowPlan(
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
    DateTime? since,
  }) {
    final start = since ?? _backfillSince(clock);
    final perType = {for (final c in productionFetchTypeCodes) c: start};
    return SyncWindowPlan(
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
}
