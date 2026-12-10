import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/core/errors/protocol_exception.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/models/ingest_result.dart';
import 'package:heliolytics/app/data/models/sync_coverage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/sync/sync_service.dart';
import 'package:heliolytics/app/data/services/sync/session.dart';
import 'package:heliolytics/app/data/services/sync/session_catalog.dart';
import 'package:heliolytics/app/data/services/sync/sync_payload.dart';

const _baseUrl = 'https://example.test';
const _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';
const _sessionId = 'sess-0001';

void main() {
  group('SyncService coverage', () {
    test('parses every measured type code', () async {
      final adapter = _RecordingAdapter(
        (options, body) => _json(options, 200, _coverage()),
      );

      final coverage = await _service(adapter).fetchCoverage();

      expect(coverage.hasData, isTrue);
      expect(coverage.types.keys, unorderedEquals(SyncCoverage.measuredTypeCodes));
      expect(coverage.lastIngestAt, DateTime.utc(2026, 10, 1, 12));
      expect(adapter.requests.single.options.uri.path, '/api/metrics/coverage');
    });

    test('a missing type code is a protocol error', () async {
      final types = {
        for (final code in SyncCoverage.measuredTypeCodes) code: null,
      }..remove('0x25');
      final adapter = _RecordingAdapter(
        (options, body) => _json(options, 200, {
          'hasData': true,
          'types': types,
        }),
      );

      await expectLater(
        _service(adapter).fetchCoverage(),
        throwsA(isA<ProtocolException>()),
      );
    });
  });

  group('SyncService ingest', () {
    test('a 200 returns the parsed ingest result', () async {
      final adapter = _RecordingAdapter(
        (options, body) => _json(options, 200, _ingestResponse()),
      );

      final result = await _service(adapter).uploadPayload(_payload());

      expect(result, isA<IngestResult>());
      expect(result.sessionId, _sessionId);
      expect(result.complete, isTrue);
      expect(result.types['0x25']!.dropped, 0);
      expect(adapter.requests.single.options.uri.path, '/api/ingest');
    });

    test('a 409 is a conflict ApiException', () async {
      final adapter = _RecordingAdapter(
        (options, body) => _json(
          options,
          409,
          {
            'error': {'code': 'session_conflict'},
          },
        ),
      );

      await expectLater(
        _service(adapter).uploadPayload(_payload()),
        throwsA(
          isA<ApiException>()
              .having((e) => e.type, 'type', ApiFailureType.conflict)
              .having((e) => e.code, 'code', 'session_conflict'),
        ),
      );
    });

    test('a retry resends the same multipart bytes', () async {
      var calls = 0;
      final adapter = _RecordingAdapter(
        (options, body) => ++calls == 1
            ? _json(options, 409, {
                'error': {'code': 'session_conflict'},
              })
            : _json(options, 200, _ingestResponse()),
      );
      final service = _service(adapter);
      final payload = _payload();

      await expectLater(
        service.uploadPayload(payload),
        throwsA(isA<ApiException>()),
      );
      final result = await service.uploadPayload(payload);

      expect(result.complete, isTrue);
      expect(adapter.requests, hasLength(2));
      expect(adapter.requests[1].body, adapter.requests[0].body);
      expect(
        adapter.requests[1].options.headers[Headers.contentTypeHeader],
        adapter.requests[0].options.headers[Headers.contentTypeHeader],
      );
    });
  });
}

Map<String, dynamic> _coverage() => {
  'hasData': true,
  'lastIngestAt': '2026-10-01T12:00:00Z',
  'dataThrough': null,
  'types': {
    for (final code in SyncCoverage.measuredTypeCodes) code: null,
  },
};

Map<String, dynamic> _ingestResponse() => {
  'sessionId': _sessionId,
  'complete': true,
  'types': {
    '0x25': {'status': 'accepted', 'dropped': 0},
  },
  'warnings': <dynamic>[],
};

SyncPayload _payload() {
  final start = DateTime.utc(2026, 10, 1, 20);
  return SyncPayload(
    session: Session(
      sessionId: _sessionId,
      startedAt: start,
      endedAt: start.add(const Duration(hours: 8)),
      deviceMac: '02:00:00:00:00:01',
      batteryPercent: 84,
    ),
    catalog: const SessionCatalog(chunked: []),
    rawByCode: {
      '0x25': Uint8List.fromList([0x00, 0xFF, 0x0D, 0x0A, 0x7F, 0x80]),
    },
  );
}

ResponseBody _json(RequestOptions options, int status, Object body) =>
    ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );

SyncService _service(HttpClientAdapter adapter) {
  final dio = Dio(BaseOptions(validateStatus: (_) => true));
  dio.httpClientAdapter = adapter;
  return SyncService(
    ApiConfigStorage(
      _MemoryStore({'api_base_url': _baseUrl, 'api_key': _apiKey}),
    ),
    dio: dio,
    signer: RequestSigner(
      now: () => 1760000000,
      nonce: () => '00112233445566778899aabbccddeeff',
    ),
  );
}

typedef _Captured = ({RequestOptions options, Uint8List body});

class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this._respond);

  final ResponseBody Function(RequestOptions options, Uint8List body) _respond;
  final List<_Captured> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final chunks = requestStream == null
        ? <Uint8List>[]
        : await requestStream.toList();
    final body = Uint8List.fromList([for (final chunk in chunks) ...chunk]);
    requests.add((options: options, body: body));
    return _respond(options, body);
  }

  @override
  void close({bool force = false}) {}
}

class _MemoryStore implements AuthKeyStore {
  _MemoryStore(this.values);

  final Map<String, String> values;

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}
