import '../../../support/memory_asset_bundle.dart';
import '../../../support/test_server.dart';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/fixture_store.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';

const _baseUrl = 'https://example.test';
const _dayKey = '2026-11-30';

void main() {
  group('NotesService', () {
    test('parses the served lines', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet('$_baseUrl/api/notes?date=$_dayKey', (server) {
        server.reply(200, {
          'dayKey': _dayKey,
          'notes': {
            'today.your-week': 'good week',
            'trends.trends-hrv.m': 'trending up',
          },
        });
      });

      final notes = await _service(dio).fetchDay(_dayKey);

      expect(notes.dayKey, _dayKey);
      expect(notes.notes, hasLength(2));
      expect(notes.text('today.your-week'), 'good week');
      expect(notes.text('trends.trends-stress.day'), isNull);
    });

    test('a 404 throws a not-found error', () async {
      final dio = _dio();
      DioAdapter(dio: dio).onGet(
        '$_baseUrl/api/notes?date=$_dayKey',
        (server) => server.reply(404, null),
      );

      await expectLater(
        _service(dio).fetchDay(_dayKey),
        throwsA(
          isA<ApiException>().having(
            (e) => e.type,
            'type',
            ApiFailureType.notFound,
          ),
        ),
      );
    });
  });
}

Dio _dio() => Dio(BaseOptions(validateStatus: (_) => true));

NotesService _service(Dio dio) => NotesService(
  testServer(url: _baseUrl),
  dio: dio,
)..fixtures = _fixtures();

FixtureStore _fixtures() => FixtureStore(bundle: MemoryAssetBundle(const {}));
