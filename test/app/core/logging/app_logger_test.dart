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
import 'package:heliolytics/app/core/logging/log_record.dart';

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
      observer: _TestObserver(store),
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

  test('opening a logger does not replay disk into Talker', () async {
    final dir = await _logDir();
    final base = DateTime.utc(2026, 12, 12, 23, 55);
    final lines = <String>[
      for (var i = 0; i < 1100; i++)
        storedLine(
          base.add(Duration(seconds: i)),
          'stored $i',
          level: i % 10 == 0 ? 'error' : 'info',
        ),
    ];
    await File(
      '${dir.path}/app-0.jsonl',
    ).writeAsString('${lines.join('\n')}\n');
    final store = LogFileStore(directory: dir);
    final logger = AppLogger.forTest(store: store);

    expect(logger.talker.history, isEmpty);

    final feed = await logger.openLogFeed();

    expect(feed.page.entries, hasLength(1100));
    expect(feed.page.entries.first.message, 'stored 1099');
    expect(feed.page.entries.last.message, 'stored 0');
    expect(feed.page.failed, isFalse);
    expect(logger.talker.history, isEmpty);
  });

  test(
    'live stream and stored line share level, timestamp and sequence',
    () async {
      final dir = await _logDir();
      final store = LogFileStore(directory: dir);
      final logger = AppLogger.forTest(store: store);

      final next = store.records.first;
      logger.log('streamed', tag: 'sync');
      final record = await next;
      await store.flush();
      final page = await store.page(offset: 0, limit: null);

      expect(record.message, '[sync] streamed');
      expect(record.level, LogLevel.info);
      expect(record.sequence, isNotNull);
      final stored = page.entries.single;
      expect(stored.message, record.message);
      expect(stored.level, LogLevel.info);
      expect(stored.sequence, record.sequence);
      expect(stored.at.isAtSameMomentAs(record.at), isTrue);
    },
  );

  test('feed delivers live events once and keeps identical events', () async {
    final dir = await _logDir();
    final store = LogFileStore(directory: dir);
    final logger = AppLogger.forTest(store: store);
    await store.append(storedLine(DateTime.utc(2026, 12, 12), 'old'));
    final feed = await logger.openLogFeed();
    final updates = <LogRecord>[];
    final subscription = feed.updates.listen(updates.add);

    logger.log('same');
    await store.flush();
    await pump();
    logger.log('same');
    await store.flush();
    await pump();

    expect(updates, hasLength(2));
    expect(updates[0].message, '[Heliolytics] same');
    expect(updates[1].message, '[Heliolytics] same');
    expect(updates[0].sequence, isNot(updates[1].sequence));
    expect(
      updates.every(
        (record) => record.sequence! > (feed.page.newestSequence ?? 0),
      ),
      isTrue,
    );
    await subscription.cancel();
  });

  test(
    'an event logged while the feed opens is neither lost nor duplicated',
    () async {
      final dir = await _logDir();
      final store = LogFileStore(directory: dir);
      final logger = AppLogger.forTest(store: store);
      for (var i = 0; i < 5; i++) {
        await store.append(
          storedLine(DateTime.utc(2026, 12, 12, 8, i), 'old $i'),
        );
      }

      final feedFuture = logger.openLogFeed();
      logger.log('during open');
      final feed = await feedFuture;
      final updates = <LogRecord>[];
      final subscription = feed.updates.listen(updates.add);
      await store.flush();
      await pump();

      final occurrences = [
        ...feed.page.entries.where(
          (record) => record.message.contains('during open'),
        ),
        ...updates.where((record) => record.message.contains('during open')),
      ];
      expect(occurrences, hasLength(1));
      await subscription.cancel();
    },
  );

  test(
    'clear removes live and stored entries and stays clear after restart',
    () async {
      final dir = await _logDir();
      final at = DateTime.utc(2026, 12, 12, 8);
      await File('${dir.path}/app-0.jsonl').writeAsString(
        '${storedLine(at, 'first')}\n${storedLine(at, 'second')}\n',
      );
      final store = LogFileStore(directory: dir);
      final logger = AppLogger.forTest(store: store);
      await logger.openLogFeed();

      expect(logger.talker.history, isEmpty);
      logger.log('queued write');
      await logger.clearLogs();

      expect(logger.talker.history, isEmpty);
      final cleared = await store.page(offset: 0, limit: null);
      expect(cleared.failed, isFalse);
      expect(cleared.entries, isEmpty);

      final restarted = AppLogger.forTest(store: LogFileStore(directory: dir));
      final feed = await restarted.openLogFeed();
      expect(feed.page.entries, isEmpty);
      expect(feed.page.failed, isFalse);
      expect(restarted.talker.history, isEmpty);
    },
  );

  test('clear reports a store it cannot empty', () async {
    final dir = await _logDir();
    final logger = AppLogger.forTest(
      store: LogFileStore(directory: Directory('${dir.path}/missing')),
    );

    await expectLater(logger.clearLogs(), throwsA(isA<LogClearException>()));
  });

  test(
    'a failed store read opens as an error page, not an empty success',
    () async {
      final dir = await _logDir();
      Directory('${dir.path}/app-0.jsonl').createSync();
      final logger = AppLogger.forTest(store: LogFileStore(directory: dir));

      final feed = await logger.openLogFeed();

      expect(feed.page.failed, isTrue);
      expect(feed.page.entries, isEmpty);
    },
  );
}

Future<Directory> _logDir() async {
  final dir = await Directory.systemTemp.createTemp('helio_logger');
  addTearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });
  File('${dir.path}/$logFormatMarkerName').writeAsStringSync('2');
  return dir;
}

Future<void> pump() => Future<void>.delayed(Duration.zero);

String storedLine(DateTime at, String message, {String level = 'info'}) =>
    jsonEncode({
      'ts': at.toIso8601String(),
      'level': level,
      'message': message,
    });

class _TestObserver extends TalkerObserver {
  _TestObserver(this.store);

  final LogFileStore store;

  @override
  void onLog(TalkerData log) {
    store.append(jsonEncode({'message': log.generateTextMessage()}));
  }
}
