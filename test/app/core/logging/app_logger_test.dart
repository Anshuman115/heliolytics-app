import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:talker/talker.dart';
import 'package:talker_dio_logger/talker_dio_logger.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/core/logging/log_file_store.dart';

const _baseUrl = 'https://example.test';
const _sentinels = [
  'SENTINEL_BODY',
  'SENTINEL_AUTH',
  'SENTINEL_ERR',
  'HL_SENT',
  '72, 76, 95, 83, 69, 78, 84',
];

void main() {
  test('HTTP logs never hold bodies, auth headers or error bodies', () async {
    final dir = await Directory.systemTemp.createTemp('helio_log_http');
    addTearDown(() => dir.delete(recursive: true));
    File('${dir.path}/$logFormatMarkerName').writeAsStringSync('2');
    final store = LogFileStore(directory: dir);
    final talker = Talker(
      settings: TalkerSettings(enabled: true, useConsoleLogs: false),
      observer: _PersistingObserver(store),
    );
    final dio = Dio(BaseOptions(validateStatus: (_) => true));
    dio.interceptors.add(
      TalkerDioLogger(talker: talker, settings: AppLogger.httpLogSettings),
    );
    final adapter = DioAdapter(
      dio: dio,
      matcher: const UrlRequestMatcher(matchMethod: true),
    );

    adapter.onPut(
      '$_baseUrl/api/imports',
      (server) => server.reply(200, '{}'),
      data: Matchers.any,
    );
    await dio.put(
      '$_baseUrl/api/imports',
      data: Uint8List.fromList([0x48, 0x4C, 0x5F, 0x53, 0x45, 0x4E, 0x54]),
      options: Options(
        headers: {
          'X-Heliolytics-Auth': 'SENTINEL_AUTH',
          Headers.contentTypeHeader: 'application/zip',
        },
      ),
    );

    adapter.onPost(
      '$_baseUrl/api/exports',
      (server) => server.reply(202, {'ok': true}),
      data: Matchers.any,
    );
    await dio.post(
      '$_baseUrl/api/exports',
      data: {'note': 'SENTINEL_BODY'},
      options: Options(headers: {'X-Heliolytics-Auth': 'SENTINEL_AUTH'}),
    );

    adapter.onGet(
      '$_baseUrl/api/daily-metrics',
      (server) => server.reply(500, {
        'error': {'message': 'SENTINEL_ERR'},
      }),
    );
    await dio.get('$_baseUrl/api/daily-metrics');

    const errorRoute = '$_baseUrl/api/error';
    adapter.onGet(errorRoute, (server) {
      server.throws(
        500,
        DioException(
          requestOptions: RequestOptions(path: errorRoute),
          response: Response<dynamic>(
            requestOptions: RequestOptions(path: errorRoute),
            statusCode: 500,
            data: {
              'error': {'message': 'SENTINEL_ERR'},
            },
          ),
          type: DioExceptionType.badResponse,
        ),
      );
    });
    try {
      await dio.get(errorRoute);
    } on DioException {
      // The interceptor saw the error; the test only reads its log output.
    }

    final history = talker.history
        .map((entry) => entry.generateTextMessage())
        .join('\n');
    final persisted = (await store.readAllLines()).join('\n');
    expect(talker.history, isNotEmpty);
    expect(persisted, isNotEmpty);
    for (final sentinel in _sentinels) {
      expect(history, isNot(contains(sentinel)), reason: sentinel);
      expect(persisted, isNot(contains(sentinel)), reason: sentinel);
    }
  });

  test('a persisted message keeps its first 2000 characters', () {
    final capped = persistedLogMessage('a' * 2001);

    expect(capped.length, persistedLogMessageMaxChars + ' [truncated]'.length);
    expect(capped, endsWith(' [truncated]'));
    expect(capped.substring(0, persistedLogMessageMaxChars), 'a' * 2000);
    expect(persistedLogMessage('short'), 'short');
  });

  test(
    'first use deletes only old app log files and writes the marker',
    () async {
      final dir = await Directory.systemTemp.createTemp('helio_log_purge');
      addTearDown(() => dir.delete(recursive: true));
      final first = File('${dir.path}/app-0.jsonl')
        ..writeAsStringSync('{"message":"old"}');
      final last = File('${dir.path}/app-4.jsonl')
        ..writeAsStringSync('{"message":"old"}');
      final keep = File('${dir.path}/notes.txt')..writeAsStringSync('keep');
      final foreign = File('${dir.path}/app-other.txt')
        ..writeAsStringSync('keep');

      final store = LogFileStore(directory: dir);

      expect(await store.readAllLines(), isEmpty);
      expect(first.existsSync(), isFalse);
      expect(last.existsSync(), isFalse);
      expect(keep.existsSync(), isTrue);
      expect(foreign.existsSync(), isTrue);
      expect(File('${dir.path}/$logFormatMarkerName').existsSync(), isTrue);

      await store.append('{"message":"new"}');
      expect(await store.readAllLines(), ['{"message":"new"}']);
    },
  );
}

class _PersistingObserver extends TalkerObserver {
  _PersistingObserver(this.store);

  final LogFileStore store;

  @override
  void onLog(TalkerData log) {
    store.append(jsonEncode({'message': log.generateTextMessage()}));
  }
}
