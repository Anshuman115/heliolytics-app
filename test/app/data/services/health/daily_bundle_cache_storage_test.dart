import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/services/health/daily_bundle_cache_storage.dart';
import 'package:hive/hive.dart';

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
    final bundle = DayBundle(
      day: const DayMetric(dayKey: '2026-08-01'),
    );

    await storage.write('2026-08-01', bundle);

    final loaded = await storage.read('2026-08-01');
    expect(loaded?.day?.dayKey, '2026-08-01');
  });

  test('an undecodable entry is a cache miss', () async {
    await box.put('2026-08-01', 'not json');

    expect(await storage.read('2026-08-01'), isNull);
  });

  test('the newest cached day is the latest key', () async {
    await storage.write(
      '2026-07-30',
      const DayBundle(day: DayMetric(dayKey: '2026-07-30')),
    );
    await storage.write(
      '2026-08-01',
      const DayBundle(day: DayMetric(dayKey: '2026-08-01')),
    );
    await storage.write(
      '2026-07-28',
      const DayBundle(day: DayMetric(dayKey: '2026-07-28')),
    );

    expect(await storage.newestDayKey(), '2026-08-01');
  });

  test('an empty cache has no newest day', () async {
    expect(await storage.newestDayKey(), isNull);
  });

  test('clear drops every entry', () async {
    await box.put('2026-08-01', 'not json');

    await storage.clear();

    expect(box.isEmpty, isTrue);
  });
}
