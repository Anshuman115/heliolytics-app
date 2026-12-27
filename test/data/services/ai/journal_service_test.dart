import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/models/journal.dart';
import 'package:heliolytics/data/services/ai/briefs_service.dart';
import 'package:heliolytics/data/services/ai/journal_service.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/api/fixture_store.dart';

import '../../../support/getx_test_helpers.dart';
import '../../../support/memory_asset_bundle.dart';
import '../../../support/test_server.dart';

const _host = 'https://example.test';
const _day = JournalDay(
  dayKey: '2026-11-28',
  tags: ['late_meal', 'sauna'],
  text: 'Late dinner.',
);

void main() {
  test('reads the notes of a range and the own tags', () async {
    final dio = Dio();
    DioAdapter(dio: dio).onGet(
      '$_host/api/journal?from=2026-11-01&to=2026-11-30',
      (server) => server.reply(200, {
        'days': [_day.toJson()],
        'ownTags': ['sauna'],
      }),
    );

    final journal = await JournalService(
      testServer(),
      dio: dio,
    ).fetchRange(from: '2026-11-01', to: '2026-11-30');

    expect(journal.ownTags, ['sauna']);
    expect(journal.day('2026-11-28').sameNote(_day), isTrue);
    expect(journal.day('2026-11-29').isEmpty, isTrue);
  });

  test('stores a day whole and tells the listeners', () async {
    final dio = Dio();
    DioAdapter(dio: dio).onPut(
      '$_host/api/journal/2026-11-28',
      (server) => server.reply(200, _day.toJson()),
      data: Matchers.any,
    );
    Object? sent;
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          sent = options.data;
          handler.next(options);
        },
      ),
    );
    final service = JournalService(testServer(), dio: dio);
    final changed = service.changes.first;

    await service.save(_day);

    expect((await changed).dayKey, '2026-11-28');
    expect(jsonDecode(utf8.decode(sent! as List<int>)), {
      'tags': ['late_meal', 'sauna'],
      'text': 'Late dinner.',
    });
  });

  test('a stored day leaves no older copy on the phone', () async {
    final connectivity = Get.put(ConnectivityState());
    addTearDown(resetGetx);
    final dio = Dio();
    DioAdapter(dio: dio)
      ..onGet(
        '$_host/api/journal?from=2026-11-28&to=2026-11-28',
        (server) => server.reply(200, {
          'days': [_day.toJson()],
          'ownTags': <String>[],
        }),
      )
      ..onPut(
        '$_host/api/journal/2026-11-28',
        (server) => server.reply(200, _day.toJson()),
        data: Matchers.any,
      );
    final service = JournalService(testServer(), dio: dio);
    Future<int> copies() async =>
        (await connectivity.store.getFromPath(RegExp('/api/journal'))).length;
    await service.fetchDay('2026-11-28');
    expect(await copies(), 1);

    await service.save(_day);
    expect(await copies(), 0);
  });

  test('a refused day throws and changes nothing', () async {
    final dio = Dio();
    DioAdapter(dio: dio).onPut(
      '$_host/api/journal/2026-11-28',
      (server) => server.reply(422, {'error': 'too many tags'}),
      data: Matchers.any,
    );
    final service = JournalService(testServer(), dio: dio);
    var changes = 0;
    service.changes.listen((_) => changes++);

    await expectLater(service.save(_day), throwsA(isA<ApiException>()));
    await pumpEventQueue();

    expect(changes, 0);
  });

  test('demo mode serves a brief, notes and effects', () async {
    final dio = Dio();
    DioAdapter(dio: dio);
    final fixtures = FixtureStore(
      bundle: MemoryAssetBundle({
        for (final name in ['briefs', 'journal', 'journal-effects'])
          'assets/fixtures/demo/$name.json': File(
            'assets/fixtures/demo/$name.json',
          ).readAsStringSync(),
      }),
    );
    final service = JournalService(testServer(), dio: dio)
      ..demo = true
      ..fixtures = fixtures;
    final briefs = BriefsService(testServer(), dio: dio)
      ..demo = true
      ..fixtures = fixtures;
    final today = todayDayKey();

    expect((await briefs.fetchDay(today)).morning?.text, isNotEmpty);
    final journal = await service.fetchRange(
      from: shiftDayKey(today, -365),
      to: today,
    );
    expect(journal.days, hasLength(6));
    expect(journal.ownTags, ['sauna']);
    expect((await service.fetchDay(shiftDayKey(today, -1))).days.single.tags, [
      'late_caffeine',
    ]);
    final effects = await service.fetchEffects();
    expect(effects.effects.map((e) => e.tag), ['alcohol', 'sauna']);
    expect(effects.waiting, hasLength(2));
  });
}
