import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/services/health/daily_bundle_cache_storage.dart';
import 'package:hive/hive.dart';

final DateTime _savedAt = DateTime.utc(2026, 8, 2, 3);

void main() {
  late Directory directory;
  late Box<String> box;
  late DailyBundleCacheStorage storage;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp(
      'heliolytics-cache-test-',
    );
    Hive.init(directory.path);
    box = await Hive.openBox<String>('bundle-cache');
    storage = DailyBundleCacheStorage(box: box);
  });

  tearDown(() async {
    await box.close();
    await directory.delete(recursive: true);
  });

  test('a written bundle reads back', () async {
    const bundle = DayBundle(day: DayMetric(dayKey: '2026-08-01'));

    await storage.write('2026-08-01', bundle, savedAt: _savedAt);

    final loaded = await storage.read('2026-08-01');
    expect(loaded?.bundle.day?.dayKey, '2026-08-01');
  });

  test('an undecodable entry is a cache miss', () async {
    await box.put('2026-08-01', 'not json');

    expect(await storage.read('2026-08-01'), isNull);
  });

  test('the newest cached day is the latest key', () async {
    await storage.write(
      '2026-07-30',
      const DayBundle(day: DayMetric(dayKey: '2026-07-30')),
      savedAt: _savedAt,
    );
    await storage.write(
      '2026-08-01',
      const DayBundle(day: DayMetric(dayKey: '2026-08-01')),
      savedAt: _savedAt,
    );
    await storage.write(
      '2026-07-28',
      const DayBundle(day: DayMetric(dayKey: '2026-07-28')),
      savedAt: _savedAt,
    );

    expect(await storage.newestDayKey(), '2026-08-01');
  });

  test('an empty cache has no newest day', () async {
    expect(await storage.newestDayKey(), isNull);
  });

  test('another account clears the earlier saved days', () async {
    await storage.bindAccount('account-a');
    await storage.write(
      '2026-08-01',
      const DayBundle(day: DayMetric(dayKey: '2026-08-01')),
      savedAt: _savedAt,
    );

    await storage.bindAccount('account-b');

    expect(await storage.read('2026-08-01'), isNull);
    expect(await storage.newestDayKey(), isNull);
  });

  test('the same account keeps its saved days', () async {
    await storage.bindAccount('account-a');
    await storage.write(
      '2026-08-01',
      const DayBundle(day: DayMetric(dayKey: '2026-08-01')),
      savedAt: _savedAt,
    );

    await storage.bindAccount('account-a');

    expect(await storage.read('2026-08-01'), isNotNull);
    expect(await storage.newestDayKey(), '2026-08-01');
  });

  test('a written bundle keeps its saved-at stamp and is not stale', () async {
    await storage.write(
      '2026-08-01',
      const DayBundle(day: DayMetric(dayKey: '2026-08-01')),
      savedAt: _savedAt,
    );

    final saved = await storage.read('2026-08-01');

    expect(saved?.savedAt, _savedAt);
    expect(saved?.stale, isFalse);
  });

  test('an entry an older build wrote is never trusted as closed', () async {
    await box.put(
      '2026-08-01',
      jsonEncode(
        const DayBundle(day: DayMetric(dayKey: '2026-08-01')).toJson(),
      ),
    );

    final saved = await storage.read('2026-08-01');

    expect(saved?.bundle.day?.dayKey, '2026-08-01');
    expect(saved?.savedAt, isNull);
    expect(saved?.isFinalFor('2026-08-01'), isFalse);
  });

  group('closed-day trust', () {
    // 2026-08-01 closes at 2026-08-01T18:30Z, midnight IST.
    SavedDay savedAt(DateTime at, {bool stale = false}) =>
        SavedDay(bundle: const DayBundle(), savedAt: at, stale: stale);

    test('a mid-day snapshot is not final', () {
      expect(
        savedAt(DateTime.utc(2026, 8, 1, 18, 29, 59)).isFinalFor('2026-08-01'),
        isFalse,
      );
      expect(
        savedAt(DateTime.utc(2026, 8, 1, 9)).isFinalFor('2026-08-01'),
        isFalse,
      );
    });

    test('a copy saved at or after IST midnight is final', () {
      expect(
        savedAt(DateTime.utc(2026, 8, 1, 18, 30)).isFinalFor('2026-08-01'),
        isTrue,
      );
      expect(
        savedAt(DateTime.utc(2026, 8, 3)).isFinalFor('2026-08-01'),
        isTrue,
      );
    });

    test('a stale copy is never final', () {
      expect(
        savedAt(DateTime.utc(2026, 8, 3), stale: true).isFinalFor('2026-08-01'),
        isFalse,
      );
    });
  });

  test('marking stale keeps every saved day and the account', () async {
    await storage.bindAccount('account-a');
    await storage.write(
      '2026-08-01',
      const DayBundle(day: DayMetric(dayKey: '2026-08-01')),
      savedAt: _savedAt,
    );
    await storage.write(
      '2026-08-02',
      const DayBundle(day: DayMetric(dayKey: '2026-08-02')),
      savedAt: _savedAt,
    );

    await storage.markAllStale();

    final first = await storage.read('2026-08-01');
    expect(first?.stale, isTrue);
    expect(first?.bundle.day?.dayKey, '2026-08-01');
    expect(first?.savedAt, _savedAt);
    expect((await storage.read('2026-08-02'))?.stale, isTrue);
    expect(await storage.newestDayKey(), '2026-08-02');
    // The account stays bound: another bind to it drops nothing.
    await storage.bindAccount('account-a');
    expect(await storage.read('2026-08-01'), isNotNull);
  });

  test('a cold restart after an upload still has the stale days', () async {
    await storage.write(
      '2026-08-01',
      const DayBundle(day: DayMetric(dayKey: '2026-08-01')),
      savedAt: _savedAt,
    );
    await storage.markAllStale();

    final restarted = DailyBundleCacheStorage(box: box);

    expect((await restarted.read('2026-08-01'))?.bundle.day, isNotNull);
  });

  test('a fresh write after marking stale is trusted again', () async {
    await storage.write(
      '2026-08-01',
      const DayBundle(),
      savedAt: DateTime.utc(2026, 8, 1, 10),
    );
    await storage.markAllStale();

    await storage.write(
      '2026-08-01',
      const DayBundle(),
      savedAt: DateTime.utc(2026, 8, 2),
    );

    expect(
      (await storage.read('2026-08-01'))?.isFinalFor('2026-08-01'),
      isTrue,
    );
  });

  test('delete drops one saved day', () async {
    await storage.write('2026-08-01', const DayBundle(), savedAt: _savedAt);

    await storage.delete('2026-08-01');

    expect(await storage.read('2026-08-01'), isNull);
  });
}
