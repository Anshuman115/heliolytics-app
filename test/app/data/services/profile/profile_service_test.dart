import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';

import '../../../../support/memory_settings.dart';

const _key =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

void main() {
  test('PUT sends one signed JSON body with every nullable key', () async {
    final adapter = _RecordingAdapter(
      (options, body) => ResponseBody.fromString('', 204),
    );
    final client = _client(adapter);
    const profile = UserProfile(
      name: null,
      birthDate: null,
      sex: null,
      heightCm: null,
      weightKg: null,
    );

    await client.submitProfile(profile);

    expect(adapter.requests, hasLength(1));
    final request = adapter.requests.single;
    expect(request.options.method, 'PUT');
    expect(request.options.uri.path, '/api/profile');
    expect(
      request.options.headers[Headers.contentTypeHeader],
      'application/json',
    );
    expect(
      request.options.headers[RequestSigner.contentShaHeaderName],
      sha256.convert(request.body).toString(),
    );
    final auth =
        request.options.headers[RequestSigner.authHeaderName] as String;
    expect(auth, startsWith('phone.'));

    final decoded =
        jsonDecode(utf8.decode(request.body)) as Map<String, dynamic>;
    expect(decoded.keys.toSet(), {
      'name',
      'birthDate',
      'sex',
      'heightCm',
      'weightKg',
    });
    expect(decoded.values.every((v) => v == null), isTrue);
  });

  test('an accepted edit reports a change', () async {
    final adapter = _RecordingAdapter(
      (options, body) => ResponseBody.fromString('', 204),
    );
    final client = _client(adapter);
    var changes = 0;
    final subscription = client.changes.listen((_) => changes++);
    addTearDown(subscription.cancel);

    await client.submitProfile(const UserProfile());
    await Future<void>.delayed(Duration.zero);

    expect(changes, 1);
  });

  group('every confirmed profile write reports a change', () {
    final writes = <String, Future<void> Function(ProfileService client)>{
      'preferences': (client) => client.submitPreferences(
        units: 'metric',
        timeFormat: '24h',
        weekStart: 'monday',
      ),
      'sleep need': (client) => client.submitSleepNeed(480),
      'extras': (client) => client.submitProfileExtras(
        activityLevel: 'mid',
        onBetaBlockers: false,
        pregnant: false,
        sleepNeedMin: null,
      ),
    };

    for (final MapEntry(:key, :value) in writes.entries) {
      test('$key: a 204 fires once, a 422 never', () async {
        var status = 204;
        final adapter = _RecordingAdapter(
          (options, body) => ResponseBody.fromString(
            status == 204 ? '' : '{"error":{"code":"bad","message":"no"}}',
            status,
          ),
        );
        final client = _client(adapter);
        var changes = 0;
        final subscription = client.changes.listen((_) => changes++);
        addTearDown(subscription.cancel);

        await value(client);
        await Future<void>.delayed(Duration.zero);
        expect(changes, 1);

        status = 422;
        await expectLater(value(client), throwsA(isA<ApiException>()));
        await Future<void>.delayed(Duration.zero);
        expect(changes, 1);
      });
    }
  });

  test('a refused edit reports no change', () async {
    final adapter = _RecordingAdapter(
      (options, body) => ResponseBody.fromString(
        '{"error":{"code":"invalid_profile","message":"no"}}',
        422,
      ),
    );
    final client = _client(adapter);
    var changes = 0;
    final subscription = client.changes.listen((_) => changes++);
    addTearDown(subscription.cancel);

    await expectLater(
      client.submitProfile(const UserProfile()),
      throwsA(isA<ApiException>()),
    );
    await Future<void>.delayed(Duration.zero);

    expect(changes, 0);
  });

  test('sends a date-only birth date and formula sex', () async {
    final adapter = _RecordingAdapter(
      (options, body) => ResponseBody.fromString('', 204),
    );
    final client = _client(adapter);

    await client.submitProfile(
      UserProfile(
        name: 'Ada',
        birthDate: DateTime(1995, 4, 12),
        sex: UserProfile.female,
        heightCm: 171.5,
        weightKg: 62,
      ),
    );

    final decoded =
        jsonDecode(utf8.decode(adapter.requests.single.body))
            as Map<String, dynamic>;
    expect(decoded['birthDate'], '1995-04-12');
    expect(decoded['sex'], 'female');
    expect(decoded['heightCm'], 171.5);
    expect(decoded['weightKg'], 62);
  });

  test('a non-204 outcome throws with the server code', () async {
    final adapter = _RecordingAdapter(
      (options, body) => ResponseBody.fromString(
        '{"error":{"code":"invalid_profile","message":"Birth date is invalid"}}',
        422,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      ),
    );
    final client = _client(adapter);

    await expectLater(
      client.submitProfile(const UserProfile()),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 422)
            .having((e) => e.code, 'code', 'invalid_profile'),
      ),
    );
  });

  test('a redirect is not followed and is reported', () async {
    final adapter = _RecordingAdapter(
      (options, body) => ResponseBody.fromString('', 307),
    );
    final client = _client(adapter);

    await expectLater(
      client.submitProfile(const UserProfile()),
      throwsA(
        isA<ApiException>().having(
          (e) => e.type,
          'type',
          ApiFailureType.redirect,
        ),
      ),
    );
    expect(adapter.requests, hasLength(1));
  });

  test('the preference write sends only the three settings keys', () async {
    final adapter = _RecordingAdapter(
      (options, body) => ResponseBody.fromString('', 204),
    );
    final client = _client(adapter);

    await client.submitPreferences(
      units: 'imperial',
      timeFormat: '12h',
      weekStart: 'sunday',
    );

    final request = adapter.requests.single;
    expect(request.options.method, 'PUT');
    expect(request.options.uri.path, '/api/profile');
    final decoded =
        jsonDecode(utf8.decode(request.body)) as Map<String, dynamic>;
    expect(decoded, {
      'units': 'imperial',
      'timeFormat': '12h',
      'weekStart': 'sunday',
    });
  });

  test('a rejected preference keeps the server message', () async {
    final adapter = _RecordingAdapter(
      (options, body) => ResponseBody.fromString(
        '{"error":{"code":"invalid_units","message":"Units must be metric or '
        'imperial"}}',
        422,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      ),
    );
    final client = _client(adapter);

    await expectLater(
      client.submitPreferences(
        units: 'stone',
        timeFormat: '24h',
        weekStart: 'monday',
      ),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 422)
            .having((e) => e.code, 'code', 'invalid_units')
            .having(
              (e) => e.message,
              'message',
              'Units must be metric or imperial',
            ),
      ),
    );
  });

  test('the sleep need write sends only that key', () async {
    final adapter = _RecordingAdapter(
      (options, body) => ResponseBody.fromString('', 204),
    );
    final client = _client(adapter);

    await client.submitSleepNeed(480);

    final request = adapter.requests.single;
    expect(request.options.method, 'PUT');
    expect(request.options.uri.path, '/api/profile');
    final decoded =
        jsonDecode(utf8.decode(request.body)) as Map<String, dynamic>;
    expect(decoded, {'sleepNeedMin': 480});
  });

  test('the age default need writes a null need', () async {
    final adapter = _RecordingAdapter(
      (options, body) => ResponseBody.fromString('', 204),
    );
    final client = _client(adapter);

    await client.submitSleepNeed(null);

    final decoded =
        jsonDecode(utf8.decode(adapter.requests.single.body))
            as Map<String, dynamic>;
    expect(decoded.containsKey('sleepNeedMin'), isTrue);
    expect(decoded['sleepNeedMin'], isNull);
  });

  test('the extras write sends the four keys and no others', () async {
    final adapter = _RecordingAdapter(
      (options, body) => ResponseBody.fromString('', 204),
    );
    final client = _client(adapter);

    await client.submitProfileExtras(
      activityLevel: 'mid',
      onBetaBlockers: true,
      pregnant: false,
      sleepNeedMin: 450,
    );

    final request = adapter.requests.single;
    expect(request.options.method, 'PUT');
    expect(request.options.uri.path, '/api/profile');
    final decoded =
        jsonDecode(utf8.decode(request.body)) as Map<String, dynamic>;
    expect(decoded, {
      'activityLevel': 'mid',
      'onBetaBlockers': true,
      'pregnant': false,
      'sleepNeedMin': 450,
    });
  });

  test(
    'the extras write sends an unset level and the age default as null',
    () async {
      final adapter = _RecordingAdapter(
        (options, body) => ResponseBody.fromString('', 204),
      );
      final client = _client(adapter);

      await client.submitProfileExtras(
        activityLevel: null,
        onBetaBlockers: false,
        pregnant: false,
        sleepNeedMin: null,
      );

      final decoded =
          jsonDecode(utf8.decode(adapter.requests.single.body))
              as Map<String, dynamic>;
      expect(decoded.keys.toSet(), {
        'activityLevel',
        'onBetaBlockers',
        'pregnant',
        'sleepNeedMin',
      });
      expect(decoded['activityLevel'], isNull);
      expect(decoded['sleepNeedMin'], isNull);
    },
  );

  test('a rejected extras write keeps the server message', () async {
    final adapter = _RecordingAdapter(
      (options, body) => ResponseBody.fromString(
        '{"error":{"code":"invalid_activity_level","message":"Activity level '
        'must be none, light, low, mid or high"}}',
        422,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      ),
    );
    final client = _client(adapter);

    await expectLater(
      client.submitProfileExtras(
        activityLevel: 'extreme',
        onBetaBlockers: false,
        pregnant: false,
        sleepNeedMin: 450,
      ),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 422)
            .having((e) => e.code, 'code', 'invalid_activity_level')
            .having(
              (e) => e.message,
              'message',
              'Activity level must be none, light, low, mid or high',
            ),
      ),
    );
  });

  test('a rejected need keeps the server message', () async {
    final adapter = _RecordingAdapter(
      (options, body) => ResponseBody.fromString(
        '{"error":{"code":"invalid_sleep_need","message":"Sleep need is '
        'outside 7 to 9 hours"}}',
        422,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      ),
    );
    final client = _client(adapter);

    await expectLater(
      client.submitSleepNeed(600),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 422)
            .having((e) => e.code, 'code', 'invalid_sleep_need')
            .having(
              (e) => e.message,
              'message',
              'Sleep need is outside 7 to 9 hours',
            ),
      ),
    );
  });
}

ProfileService _client(HttpClientAdapter adapter) {
  final dio = Dio(BaseOptions(validateStatus: (_) => true));
  dio.httpClientAdapter = adapter;
  final config = ApiConfig.parse('https://example.test', _key);
  return ProfileService(
    config,
    phone: UserProfileStorage(testSettings),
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
