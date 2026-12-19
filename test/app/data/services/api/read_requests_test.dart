import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/read_requests.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';

const String _baseUrl = 'https://example.test';
const String _apiKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';
const String _otherKey =
    'phone.ff0102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';
const String _day = '2026-11-30';
const String _path = NotesService.path;

/// Records each GET and can hold it open, so a second identical read starts
/// while the first is still in flight.
class _RecordingAdapter implements HttpClientAdapter {
  final List<Uri> requests = [];
  final List<Completer<void>> _gates = [];
  bool hold = false;
  int Function(int index)? statusFor;
  Map<String, dynamic> Function(int index)? bodyFor;

  @override
  void close({bool force = false}) {}

  void releaseAll() {
    for (final gate in _gates) {
      if (!gate.isCompleted) gate.complete();
    }
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final index = requests.length;
    requests.add(options.uri);
    if (hold) {
      final gate = Completer<void>();
      _gates.add(gate);
      await gate.future;
    }
    final status = statusFor?.call(index) ?? 200;
    final body = status == 200
        ? bodyFor?.call(index) ?? {'value': index}
        : {
            'error': {
              'code': status == 401 ? 'unauthorized' : 'failed',
              'message': 'no',
            },
          };
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

Future<void> _waitFor(_RecordingAdapter adapter, int count) async {
  for (var tick = 0; tick < 50 && adapter.requests.length < count; tick++) {
    await Future<void>.delayed(Duration.zero);
  }
}

NotesService _service(Dio dio, {String url = _baseUrl, String key = _apiKey}) =>
    NotesService(ApiConfig.parse(url, key), dio: dio);

void main() {
  late _RecordingAdapter adapter;
  late Dio dio;

  setUp(() {
    ReadRequests.instance.reset();
    adapter = _RecordingAdapter();
    dio = Dio(BaseOptions(validateStatus: (_) => true))
      ..httpClientAdapter = adapter;
  });

  tearDown(() => ReadRequests.instance.reset());

  test('identical in-flight reads share one GET', () async {
    adapter.hold = true;
    final service = _service(dio);

    final first = service.getJsonObject(_path, query: {'date': _day});
    final second = service.getJsonObject(_path, query: {'date': _day});
    await _waitFor(adapter, 1);

    expect(adapter.requests, hasLength(1));
    adapter.releaseAll();
    final replies = await Future.wait([first, second]);

    expect(replies.first, replies.last);
  });

  test('the same parameters in another order share the read', () async {
    adapter.hold = true;
    final service = _service(dio);

    final first = service.getJsonObject(
      _path,
      query: {'from': _day, 'to': _day},
    );
    final second = service.getJsonObject(
      _path,
      query: {'to': _day, 'from': _day},
    );
    await _waitFor(adapter, 1);

    expect(adapter.requests, hasLength(1));
    adapter.releaseAll();
    await Future.wait([first, second]);
  });

  test('different days never share a read', () async {
    adapter.hold = true;
    final service = _service(dio);

    final first = service.getJsonObject(_path, query: {'date': _day});
    final second = service.getJsonObject(_path, query: {'date': '2026-11-29'});
    await _waitFor(adapter, 2);

    expect(adapter.requests, hasLength(2));
    adapter.releaseAll();
    await Future.wait([first, second]);
  });

  test('different series never share a read', () async {
    adapter.hold = true;
    final service = _service(dio);

    final first = service.getJsonObject(
      '/api/metrics/series',
      query: {'from': _day, 'to': _day},
    );
    final second = service.getJsonObject(
      '/api/metrics/series',
      query: {'from': _day, 'to': _day, 'metric': 'hrv'},
    );
    final third = service.getJsonObject(
      '/api/metrics/hr',
      query: {'from': _day, 'to': _day},
    );
    await _waitFor(adapter, 3);

    expect(adapter.requests, hasLength(3));
    adapter.releaseAll();
    await Future.wait([first, second, third]);
  });

  test('another account or server never shares a read', () async {
    adapter.hold = true;

    final sameAccount = _service(dio);
    final otherAccount = _service(dio, key: _otherKey);
    final otherServer = _service(dio, url: 'https://other.test');

    final reads = [
      sameAccount.getJsonObject(_path, query: {'date': _day}),
      otherAccount.getJsonObject(_path, query: {'date': _day}),
      otherServer.getJsonObject(_path, query: {'date': _day}),
    ];
    await _waitFor(adapter, 3);

    expect(adapter.requests, hasLength(3));
    adapter.releaseAll();
    await Future.wait(reads);
  });

  test('a refused key is never kept for the next read', () async {
    adapter.statusFor = (index) => index == 0 ? 401 : 200;
    final service = _service(dio);

    await expectLater(
      service.getJsonObject(_path, query: {'date': _day}),
      throwsA(
        isA<ApiException>().having(
          (error) => error.type,
          'type',
          ApiFailureType.unauthorized,
        ),
      ),
    );
    final reply = await service.getJsonObject(_path, query: {'date': _day});

    expect(reply, {'value': 1});
    expect(adapter.requests, hasLength(2));
  });

  test('a failed read is not kept either', () async {
    adapter.statusFor = (index) => index == 0 ? 500 : 200;
    final service = _service(dio);

    await expectLater(
      service.getJsonObject(_path, query: {'date': _day}),
      throwsA(isA<ApiException>()),
    );
    await service.getJsonObject(_path, query: {'date': _day});

    expect(adapter.requests, hasLength(2));
  });

  test('an ingest ends the epoch so a late read cannot answer', () async {
    adapter
      ..hold = true
      ..bodyFor = (index) => {'value': index};
    final service = _service(dio);

    final before = service.getJsonObject(_path, query: {'date': _day});
    await _waitFor(adapter, 1);
    ReadRequests.instance.invalidate();
    final after = service.getJsonObject(_path, query: {'date': _day});
    await _waitFor(adapter, 2);

    expect(adapter.requests, hasLength(2));
    adapter.releaseAll();
    final oldReply = await before;
    final newReply = await after;

    expect(oldReply['value'], 0);
    expect(newReply['value'], 1);
  });

  group('an accepted write ends the read epoch', () {
    Future<void> postWhileReadIsHeld(NotesService service) async {
      adapter.hold = false;
      final request = await service.buildJsonPost('/api/anything', {'a': 1});
      await service.send(request);
      adapter.hold = true;
    }

    test('a read in flight before a POST is not joined after it', () async {
      adapter
        ..hold = true
        ..bodyFor = (index) => {'value': index};
      final service = _service(dio);

      final before = service.getJsonObject(_path, query: {'date': _day});
      await _waitFor(adapter, 1);
      await postWhileReadIsHeld(service);
      final after = service.getJsonObject(_path, query: {'date': _day});
      await _waitFor(adapter, 3);

      expect(adapter.requests, hasLength(3));
      adapter.releaseAll();
      expect((await before)['value'], 0);
      expect((await after)['value'], 2);
    });

    test('a refused write keeps the read shared', () async {
      adapter
        ..hold = true
        ..statusFor = (index) => index == 1 ? 422 : 200;
      final service = _service(dio);

      final before = service.getJsonObject(_path, query: {'date': _day});
      await _waitFor(adapter, 1);
      await postWhileReadIsHeld(service);
      final after = service.getJsonObject(_path, query: {'date': _day});

      expect(identical(before, after), isTrue);
      adapter.releaseAll();
      await before;
    });
  });

  test('a completed read is not cached for the next one', () async {
    final service = _service(dio);

    await service.getJsonObject(_path, query: {'date': _day});
    await service.getJsonObject(_path, query: {'date': _day});

    expect(adapter.requests, hasLength(2));
  });
}
