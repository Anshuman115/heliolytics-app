import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/core/errors/protocol_exception.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/models/ingest_result.dart';
import 'package:heliolytics/app/data/models/sync_coverage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/sync/cloud_sync_repository.dart';
import 'package:heliolytics/app/data/services/sync/sync_service.dart';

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
      expect(
        coverage.types.keys,
        unorderedEquals(SyncCoverage.measuredTypeCodes),
      );
      expect(coverage.types['0x46'], isNull);
      expect(coverage.cursors['0x26'], DateTime.utc(2026, 10, 1, 8));
      expect(coverage.cursors['0x46'], DateTime.utc(2026, 10, 1, 9));
      expect(coverage.cursors['ch0049_08'], DateTime.utc(2026, 10, 1, 10));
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

  group('SyncService destination', () {
    test('is the origin and key fingerprint', () async {
      final service = _service(_RecordingAdapter(_never));

      final destination = await service.destination();

      expect(destination, startsWith('$_baseUrl\n'));
      expect(destination, isNot(contains(_apiKey)));
    });

    test('is null when the Cloud API is not configured', () async {
      final service = _service(
        _RecordingAdapter(_never),
        store: _MemoryStore(const {}),
      );

      expect(await service.destination(), isNull);
    });

    test('changes when the origin changes', () async {
      final store = _MemoryStore({
        'api_base_url': _baseUrl,
        'api_key': _apiKey,
      });
      final service = _service(_RecordingAdapter(_never), store: store);
      final before = await service.destination();

      store.values['api_base_url'] = 'https://other.test';

      expect(await service.destination(), isNot(before));
    });
  });

  group('no sample data on ingest or coverage', () {
    // A bare 404 is the one answer other routes replace with a bundled
    // fixture. Coverage and ingest must surface it, in release and debug.
    for (final allowed in [false, true]) {
      test('a bare 404 is an error with fixturesAllowed=$allowed', () async {
        final fixtures = _MockFixtures();
        final adapter = _RecordingAdapter(
          (options, body) => ResponseBody.fromString('', 404),
        );
        final service = _service(adapter)
          ..fixtures = fixtures
          ..fixturesAllowed = allowed;
        expect(service.demo, isFalse);

        await expectLater(
          service.fetchCoverage(),
          throwsA(
            isA<ApiException>().having(
              (e) => e.type,
              'type',
              ApiFailureType.notFound,
            ),
          ),
        );
        await expectLater(
          service.uploadPayload(await _request(service)),
          throwsA(
            isA<ApiException>().having(
              (e) => e.type,
              'type',
              ApiFailureType.notFound,
            ),
          ),
        );

        verifyZeroInteractions(fixtures);
        expect(adapter.requests, hasLength(2));
      });
    }
  });

  group('SyncService ingest', () {
    test('a 200 returns the parsed ingest result', () async {
      final adapter = _RecordingAdapter(
        (options, body) => _json(options, 200, _ingestResponse()),
      );
      final service = _service(adapter);

      final result = await service.uploadPayload(await _request(service));

      expect(result, isA<IngestResult>());
      expect(result.sessionId, _sessionId);
      expect(result.complete, isTrue);
      expect(result.types['0x25']!.dropped, 0);
      expect(adapter.requests.single.options.uri.path, '/api/ingest');
      expect(
        adapter.requests.single.options.headers[Headers.contentTypeHeader],
        'multipart/form-data; boundary=test',
      );
    });

    test('a response for another session is a protocol error', () async {
      final adapter = _RecordingAdapter(
        (options, body) => _json(options, 200, {
          ..._ingestResponse(),
          'sessionId': 'another',
        }),
      );
      final service = _service(adapter);

      await expectLater(
        service.uploadPayload(await _request(service)),
        throwsA(isA<ProtocolException>()),
      );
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
      final service = _service(adapter);

      await expectLater(
        service.uploadPayload(await _request(service)),
        throwsA(
          isA<ApiException>()
              .having((e) => e.type, 'type', ApiFailureType.conflict)
              .having((e) => e.code, 'code', 'session_conflict'),
        ),
      );
    });

    test('a retry sends identical bytes with a fresh signature', () async {
      var calls = 0;
      final adapter = _RecordingAdapter(
        (options, body) => ++calls == 1
            ? _json(options, 503, {
                'error': {'code': 'busy'},
              })
            : _json(options, 200, _ingestResponse()),
      );
      var nonce = 0;
      final service = _service(
        adapter,
        signer: RequestSigner(
          now: () => 1760000000,
          nonce: () => 'nonce-${nonce++}',
        ),
      );
      final request = await _request(service);

      await expectLater(
        service.uploadPayload(request),
        throwsA(isA<ApiException>()),
      );
      final result = await service.uploadPayload(request);

      expect(result.complete, isTrue);
      expect(adapter.requests, hasLength(2));
      expect(adapter.requests[1].body, adapter.requests[0].body);
      expect(
        adapter.requests[1].options.headers[Headers.contentTypeHeader],
        adapter.requests[0].options.headers[Headers.contentTypeHeader],
      );
      expect(
        adapter.requests[1].options.headers[RequestSigner.authHeaderName],
        isNot(adapter.requests[0].options.headers[RequestSigner.authHeaderName]),
      );
      expect(
        adapter.requests[1].options.headers[RequestSigner.contentShaHeaderName],
        adapter.requests[0].options.headers[RequestSigner.contentShaHeaderName],
      );
    });

    test('a configuration change drops the prepared bytes', () async {
      final store = _MemoryStore({
        'api_base_url': _baseUrl,
        'api_key': _apiKey,
      });
      final adapter = _RecordingAdapter(
        (options, body) => _json(options, 200, _ingestResponse()),
      );
      final service = _service(adapter, store: store);
      final request = await _request(service);

      store.values['api_base_url'] = 'https://other.test';

      await expectLater(
        service.uploadPayload(request),
        throwsA(isA<StaleUploadTarget>()),
      );
      expect(adapter.requests, isEmpty);
    });

    test('a changed API key drops the prepared bytes', () async {
      final store = _MemoryStore({
        'api_base_url': _baseUrl,
        'api_key': _apiKey,
      });
      final adapter = _RecordingAdapter(
        (options, body) => _json(options, 200, _ingestResponse()),
      );
      final service = _service(adapter, store: store);
      final request = await _request(service);

      store.values['api_key'] =
          'phone.${'a' * 64}';

      await expectLater(
        service.uploadPayload(request),
        throwsA(isA<StaleUploadTarget>()),
      );
      expect(adapter.requests, isEmpty);
    });

    test('an unconfigured Cloud API sends nothing', () async {
      final adapter = _RecordingAdapter(_never);
      final service = _service(adapter, store: _MemoryStore(const {}));
      final request = SyncUploadRequest(
        sessionId: _sessionId,
        body: Uint8List.fromList([1, 2, 3]),
        contentType: 'multipart/form-data; boundary=test',
        destination: 'gone',
      );

      await expectLater(
        service.uploadPayload(request),
        throwsA(isA<ApiNotConfigured>()),
      );
      expect(adapter.requests, isEmpty);
    });

    test('demo mode accepts without sending', () async {
      final adapter = _RecordingAdapter(_never);
      final service = _service(adapter, store: _MemoryStore(const {}));
      service.demo = true;
      final request = SyncUploadRequest(
        sessionId: _sessionId,
        body: Uint8List.fromList([1, 2, 3]),
        contentType: 'multipart/form-data; boundary=test',
        destination: SyncService.demoDestination,
      );

      final result = await service.uploadPayload(request);

      expect(result.complete, isTrue);
      expect(result.sessionId, _sessionId);
      expect(adapter.requests, isEmpty);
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
  'cursors': {
    '0x26': '2026-10-01T08:00:00Z',
    '0x46': '2026-10-01T09:00:00Z',
    'ch0049_08': '2026-10-01T10:00:00Z',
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

Future<SyncUploadRequest> _request(SyncService service) async =>
    SyncUploadRequest(
      sessionId: _sessionId,
      body: Uint8List.fromList([0x00, 0xFF, 0x0D, 0x0A, 0x7F, 0x80]),
      contentType: 'multipart/form-data; boundary=test',
      destination: (await service.destination())!,
    );

ResponseBody _json(RequestOptions options, int status, Object body) =>
    ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );

ResponseBody _never(RequestOptions options, Uint8List body) =>
    throw StateError('no request expected');

SyncService _service(
  HttpClientAdapter adapter, {
  _MemoryStore? store,
  RequestSigner? signer,
}) {
  final dio = Dio(BaseOptions(validateStatus: (_) => true));
  dio.httpClientAdapter = adapter;
  return SyncService(
    ApiConfigStorage(
      store ??
          _MemoryStore({
            'api_base_url': _baseUrl,
            'api_key': _apiKey,
          }),
    ),
    dio: dio,
    signer:
        signer ??
        RequestSigner(
          now: () => 1760000000,
          nonce: () => '00112233445566778899aabbccddeeff',
        ),
  );
}

class _MockFixtures extends Mock implements FixtureStore {}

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
