import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/models/sync_coverage.dart';
import 'package:heliolytics/app/data/services/sync/sync_window.dart';

void main() {
  final now = DateTime(2026, 7, 26, 12);

  test('an empty backend fetches every type from the history floor', () {
    final plan = SyncWindow.plan(
      coverage: SyncCoverage(
        hasData: false,
        types: {for (final code in productionFetchTypeCodes) code: null},
      ),
      now: now,
    );

    for (final code in productionFetchTypeCodes) {
      expect(SyncWindow.sinceForType(plan, code), historyStart);
    }
    expect(
      plan.logLines.first,
      'Fetch: backend empty - first sync from 2024-01-01',
    );
  });

  test('a type with no coverage starts at the history floor', () {
    final through = now.subtract(const Duration(hours: 2));
    final plan = SyncWindow.plan(
      coverage: SyncCoverage(
        hasData: true,
        dataThrough: through,
        types: {'0x01': through},
      ),
      now: now,
    );

    expect(
      SyncWindow.sinceForType(plan, '0x01'),
      through.subtract(const Duration(minutes: syncCoverageOverlapMinutes)),
    );
    expect(
      SyncWindow.sinceForType(plan, '0x25'),
      historyStart,
      reason: 'A type the server holds nothing for starts at the floor',
    );
  });

  test('a raw-only type ignores the server watermark', () {
    final through = now.subtract(const Duration(hours: 2));
    final plan = SyncWindow.plan(
      coverage: SyncCoverage(
        hasData: true,
        dataThrough: through,
        types: {'0x01': through},
      ),
      now: now,
    );

    expect(SyncWindow.sinceForType(plan, '0x26'), historyStart);
  });

  test('raw-only types start at the history floor without a row', () {
    final plan = SyncWindow.plan(
      coverage: const SyncCoverage(hasData: true, types: {}),
      now: now,
    );

    expect(SyncWindow.sinceForType(plan, '0x26'), historyStart);
  });

  test('covered types continue from their coverage mark less the overlap', () {
    final through = now.subtract(const Duration(hours: 2));
    final plan = SyncWindow.plan(
      coverage: SyncCoverage(
        hasData: true,
        dataThrough: through,
        types: {'0x01': through},
      ),
      now: now,
    );

    expect(
      SyncWindow.sinceForType(plan, '0x01'),
      through.subtract(const Duration(minutes: syncCoverageOverlapMinutes)),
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

  test('unavailable coverage backfills every type from the 20-day window', () {
    final plan = SyncWindow.plan(now: now);

    final since = now.subtract(const Duration(days: initialSyncBackfillDays));
    for (final code in productionFetchTypeCodes) {
      expect(SyncWindow.sinceForType(plan, code), since);
    }
  });

  test('a stored cursor below 1388505600 is clamped to 1388505600', () {
    final low = DateTime.fromMillisecondsSinceEpoch(1000000000 * 1000, isUtc: true);
    final plan = SyncWindow.plan(
      coverage: SyncCoverage(
        hasData: true,
        types: {for (final code in productionFetchTypeCodes) code: null},
        cursors: {'0x08': low},
      ),
      now: now,
    );

    expect(
      SyncWindow.sinceForType(plan, '0x08'),
      DateTime.fromMillisecondsSinceEpoch(1388505600 * 1000, isUtc: true),
    );
  });

  test('a stored cursor more than an hour ahead is repaired 48 hours back', () {
    final ahead = now.add(const Duration(hours: 2));
    final plan = SyncWindow.plan(
      coverage: SyncCoverage(
        hasData: true,
        types: {for (final code in productionFetchTypeCodes) code: null},
        cursors: {'0x08': ahead},
      ),
      now: now,
    );

    expect(
      SyncWindow.sinceForType(plan, '0x08'),
      now.subtract(const Duration(hours: 48)),
    );
  });

  test('on write, more than an hour ahead becomes now; 30 min ahead is kept', () {
    final twoHours = now.add(const Duration(hours: 2));
    final thirtyMinutes = now.add(const Duration(minutes: 30));

    expect(SyncWindow.repairCursorOnWrite(twoHours, now), now);
    expect(SyncWindow.repairCursorOnWrite(thirtyMinutes, now), thirtyMinutes);
  });
}
