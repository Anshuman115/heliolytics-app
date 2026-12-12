import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/app/data/models/export_job.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/backup/export_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _baseUrl = 'https://example.test';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';
const _job = {
  'jobId': 'exp_09',
  'state': 'running',
  'percent': 62,
  'tableCount': 31,
  'tables': ['heart_rate', 'sleep_session', 'stress'],
  'runs30': <Map<String, dynamic>>[],
};

void main() {
  group('ExportService', () {
    test('reads a job with its progress and copy history', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/exports/exp_01',
        (server) => server.reply(200, {
          'jobId': 'exp_01',
          'state': 'ready',
          'percent': 100,
          'url': 'https://example.invalid/export-exp_01.zip',
          'sizeBytes': 14200000,
          'tableCount': 31,
          'tables': ['heart_rate'],
          'error': null,
          'runs30': [
            {
              'at': '2026-12-05T03:00:00Z',
              'ok': true,
              'errorCode': null,
              'records': 120000,
              'settings': 12,
              'skipped': 0,
              'sizeBytes': 14200000,
              'tableCount': 31,
            },
          ],
        }),
      );

      final job = await _service(dio).status('exp_01');

      expect(job.state, ExportState.ready);
      expect(job.savedCount, 1);
      expect(job.lastCopy!.fileName, 'hl-2026-12-05.zip');
    });

    test('a 404 without a body reads the route fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/exports/exp_01',
        (server) => server.reply(404, null),
      );

      final job = await _service(dio).status('exp_01');

      expect(job.state, ExportState.ready);
      expect(job.tableCount, 31);
      expect(job.savedCount, 5);
      expect(job.missedCount, 1);
      expect(job.lastCopy!.sizeBytes, 14200000);
    });

    test('an id with reserved punctuation stays one path segment', () async {
      final dio = _dio();
      const id = 'a/b?c#d%';
      final encoded = Uri.encodeComponent(id);
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/exports/$encoded',
        (server) => server.reply(200, {..._job, 'jobId': id}),
      );

      final job = await _service(dio).status(id);

      expect(job.jobId, id);
    });

    test('a server error is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/exports/exp_01',
        (server) => server.reply(500, null),
      );

      await expectLater(
        _service(dio).status('exp_01'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.serverError,
          ),
        ),
      );
    });

    test('starting the daily backup posts every table', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPost(
        '$_baseUrl/api/exports',
        (server) => server.reply(202, _job),
        data: utf8.encode(jsonEncode(ExportService.dailyBody)),
        headers: {Headers.contentTypeHeader: 'application/json'},
      );

      final job = await _service(dio).startDaily();

      expect(job.jobId, 'exp_09');
      expect(job.isRunning, isTrue);
      expect(job.packedTables, 19);
      expect(job.tables, ['heart_rate', 'sleep_session', 'stress']);
    });

    test('a 404 on the start is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPost(
        '$_baseUrl/api/exports',
        (server) => server.reply(404, null),
        data: utf8.encode(jsonEncode(ExportService.dailyBody)),
        headers: {Headers.contentTypeHeader: 'application/json'},
      );

      await expectLater(
        _service(dio).startDaily(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.notFound,
          ),
        ),
        reason: 'a write must never report a fixture as success',
      );
    });

    test('starting a range export posts the dates and tables', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPost(
        '$_baseUrl/api/exports',
        (server) => server.reply(202, _job),
        data: utf8.encode(
          jsonEncode({
            'from': '2026-11-01',
            'to': '2026-11-30',
            'tables': ['heart_rate', 'sleep'],
          }),
        ),
        headers: {Headers.contentTypeHeader: 'application/json'},
      );

      final job = await _service(dio).startRange(
        from: '2026-11-01',
        to: '2026-11-30',
        tables: const ['heart_rate', 'sleep'],
      );

      expect(job.jobId, 'exp_09');
      expect(job.isRunning, isTrue);
    });

    test('a 404 on the range start is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPost(
        '$_baseUrl/api/exports',
        (server) => server.reply(404, null),
        data: utf8.encode(
          jsonEncode({
            'from': '2026-11-01',
            'to': '2026-11-30',
            'tables': ['heart_rate', 'sleep'],
          }),
        ),
        headers: {Headers.contentTypeHeader: 'application/json'},
      );

      await expectLater(
        _service(dio).startRange(
          from: '2026-11-01',
          to: '2026-11-30',
          tables: const ['heart_rate', 'sleep'],
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.notFound,
          ),
        ),
        reason: 'a write must never report a fixture as success',
      );
    });

    test(
      'a server error on the start is not replaced by the fixture',
      () async {
        final dio = _dio();
        DioAdapter(dio: dio).onPost(
          '$_baseUrl/api/exports',
          (server) => server.reply(503, null),
          data: utf8.encode(jsonEncode(ExportService.dailyBody)),
          headers: {Headers.contentTypeHeader: 'application/json'},
        );

        await expectLater(
          _service(dio).startDaily(),
          throwsA(
            isA<ApiException>().having(
              (e) => e.type,
              'type',
              ApiFailureType.serverBusy,
            ),
          ),
        );
      },
    );

    test('cancelling a job returns it stopped as cancelled', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPost(
        '$_baseUrl/api/exports/exp_09/cancel',
        (server) => server.reply(200, {
          ..._job,
          'state': 'failed',
          'error': 'cancelled',
        }),
      );

      final job = await _service(dio).cancel('exp_09');

      expect(job.jobId, 'exp_09');
      expect(job.isFailed, isTrue);
      expect(job.isRunning, isFalse);
      expect(job.error, 'cancelled');
    });

    test('a 404 on cancel is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPost(
        '$_baseUrl/api/exports/exp_09/cancel',
        (server) => server.reply(404, null),
      );

      await expectLater(
        _service(dio).cancel('exp_09'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.notFound,
          ),
        ),
        reason: 'a write must never report a fixture as success',
      );
    });

    test('a server error on cancel is not replaced by the fixture', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onPost(
        '$_baseUrl/api/exports/exp_09/cancel',
        (server) => server.reply(500, null),
      );

      await expectLater(
        _service(dio).cancel('exp_09'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.serverError,
          ),
        ),
      );
    });
  });
}

Dio _dio() => Dio(BaseOptions(validateStatus: (_) => true));

ExportService _service(Dio dio) => ExportService(
  ApiConfigStorage(
    _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
  ),
  dio: dio,
  signer: RequestSigner(
    now: () => 1760000000,
    nonce: () => '00112233445566778899aabbccddeeff',
  ),
)..fixtures = _fixtures();

FixtureStore _fixtures() => FixtureStore(
  bundle: _MemoryBundle({
    for (final path in _assets) path: File(path).readAsStringSync(),
  }),
);

const _assets = [
  'assets/fixtures/routes/export-job.json',
  'assets/fixtures/routes/export-job-cancelled.json',
];

class _MemoryBundle extends CachingAssetBundle {
  _MemoryBundle(this.values);

  final Map<String, String> values;

  @override
  Future<ByteData> load(String key) async {
    final value = values[key];
    if (value == null) {
      throw FlutterError('Unable to load asset: $key');
    }
    return ByteData.sublistView(utf8.encode(value));
  }
}

class _MemoryStore implements AuthKeyStore {
  _MemoryStore(this.values);

  final Map<String, String> values;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}
