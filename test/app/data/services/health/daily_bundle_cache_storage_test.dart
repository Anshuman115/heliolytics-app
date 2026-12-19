import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/services/api/read_requests.dart';
import 'package:heliolytics/app/data/services/health/daily_bundle_cache_storage.dart';
import 'package:hive/hive.dart';

void main() {
  late Directory directory;
  late Box<String> box;
  late DailyBundleCacheStorage storage;

  setUp(() async {
    ReadRequests.instance.reset();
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
    const bundle = DayBundle(
      day: DayMetric(dayKey: '2026-08-01'),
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

  test('another account clears the earlier saved days', () async {
    await storage.bindAccount('account-a');
    await storage.write(
      '2026-08-01',
      const DayBundle(day: DayMetric(dayKey: '2026-08-01')),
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
    );

    await storage.bindAccount('account-a');

    expect(await storage.read('2026-08-01'), isNotNull);
    expect(await storage.newestDayKey(), '2026-08-01');
  });

  test('clear drops the days and keeps the account', () async {
    await storage.bindAccount('account-a');
    await storage.write(
      '2026-08-01',
      const DayBundle(day: DayMetric(dayKey: '2026-08-01')),
    );

    await storage.clear();
    await storage.write(
      '2026-08-02',
      const DayBundle(day: DayMetric(dayKey: '2026-08-02')),
    );

    expect(await storage.read('2026-08-01'), isNull);
    expect(await storage.read('2026-08-02'), isNotNull);
    expect(await storage.newestDayKey(), '2026-08-02');
  });

  test('delete ends the read epoch so the old day cannot answer', () async {
    final gate = Completer<Map<String, dynamic>>();
    final old = ReadRequests.instance.share(
      account: 'account',
      path: '/api/sleep',
      query: {'from': '2026-08-01', 'to': '2026-08-01'},
      read: () => gate.future,
    );

    await storage.delete('2026-08-01');
    final current = ReadRequests.instance.share(
      account: 'account',
      path: '/api/sleep',
      query: {'from': '2026-08-01', 'to': '2026-08-01'},
      read: () async => {'value': 'fresh'},
    );

    expect(identical(old, current), isFalse);
    gate.complete({'value': 'stale'});
    await expectLater(old, completion({'value': 'stale'}));
    await expectLater(current, completion({'value': 'fresh'}));
  });

  test('clear ends the read epoch after an accepted ingest', () async {
    final gate = Completer<Map<String, dynamic>>();
    final old = ReadRequests.instance.share(
      account: 'account',
      path: '/api/daily-metrics',
      query: {'from': '2026-08-01', 'to': '2026-08-01'},
      read: () => gate.future,
    );

    await storage.clear();
    final current = ReadRequests.instance.share(
      account: 'account',
      path: '/api/daily-metrics',
      query: {'from': '2026-08-01', 'to': '2026-08-01'},
      read: () async => {'value': 'fresh'},
    );

    expect(identical(old, current), isFalse);
    gate.complete({'value': 'stale'});
    await expectLater(current, completion({'value': 'fresh'}));
    await old;
  });
}
