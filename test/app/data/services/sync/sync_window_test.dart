import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/models/sync_coverage.dart';
import 'package:heliolytics/app/data/services/sync/sync_window.dart';

void main() {
  final now = DateTime(2026, 7, 26, 12);

  test('clean backend honors the selected first-sync range', () {
    final coverage = SyncCoverage(
      hasData: false,
      types: {for (final code in productionFetchTypeCodes) code: null},
    );

    final plan = SyncWindow.plan(
      coverage: coverage,
      userBackfillDays: 14,
      now: now,
    );

    final since = now.subtract(const Duration(days: 14));
    for (final code in productionFetchTypeCodes) {
      expect(SyncWindow.sinceForType(plan, code), since);
    }
    expect(plan.logLines.first, contains('last 14 days'));
  });

  test('clean backend defaults to the full first-sync range', () {
    final plan = SyncWindow.plan(
      coverage: SyncCoverage(
        hasData: false,
        types: {for (final code in productionFetchTypeCodes) code: null},
      ),
      now: now,
    );

    final since = now.subtract(const Duration(days: initialSyncBackfillDays));
    for (final code in productionFetchTypeCodes) {
      expect(SyncWindow.sinceForType(plan, code), since);
    }
  });

  test('existing backend data continues to use per-type coverage', () {
    final through = now.subtract(const Duration(hours: 2));
    final plan = SyncWindow.plan(
      coverage: SyncCoverage(
        hasData: true,
        dataThrough: through,
        types: {'0x01': through},
      ),
      userBackfillDays: 14,
      now: now,
    );

    expect(
      SyncWindow.sinceForType(plan, '0x01'),
      through.subtract(const Duration(minutes: syncCoverageOverlapMinutes)),
    );
    expect(
      SyncWindow.sinceForType(plan, '0x25'),
      now.subtract(const Duration(days: initialSyncBackfillDays)),
      reason: 'A different type never inherits the global display watermark',
    );
  });
  test(
    'partial accepted prefix uses its watermark plus normal overlap, never the trailing fragment time',
    () {
      final accepted = now.subtract(const Duration(days: 1, hours: 3));
      final laterDisplayWatermark = now.subtract(const Duration(minutes: 10));
      final coverage = SyncCoverage(
        hasData: true,
        dataThrough: laterDisplayWatermark,
        types: {'0x25': accepted, '0x01': laterDisplayWatermark},
      );
      final plan = SyncWindow.plan(coverage: coverage, now: now);
      expect(
        SyncWindow.sinceForType(plan, '0x25'),
        accepted.subtract(const Duration(minutes: syncCoverageOverlapMinutes)),
      );
      expect(
        SyncWindow.sinceForType(plan, '0x01'),
        laterDisplayWatermark.subtract(
          const Duration(minutes: syncCoverageOverlapMinutes),
        ),
      );
    },
  );

  test('unavailable coverage backfills every type from the full range', () {
    final plan = SyncWindow.plan(userBackfillDays: 3, now: now);

    final since = now.subtract(const Duration(days: initialSyncBackfillDays));
    for (final code in productionFetchTypeCodes) {
      expect(SyncWindow.sinceForType(plan, code), since);
    }
  });
}
