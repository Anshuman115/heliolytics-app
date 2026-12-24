import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart' hide Matcher;

import 'package:heliolytics/data/services/api/api_endpoint_policy.dart';
import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/api/server_sign_in.dart';

const _origin = 'https://health.example.com';

void main() {
  late Dio dio;
  late DioAdapter adapter;
  late ServerConnection server;
  late ServerSignIn signIn;

  setUp(() {
    dio = Dio(BaseOptions(validateStatus: (_) => true));
    adapter = DioAdapter(dio: dio);
    server = ServerConnection();
    signIn = ServerSignIn(
      server,
      deviceName: () async => 'Pixel 9',
      dio: dio,
      policy: ApiEndpointPolicy.production,
    );
  });

  Matcher saysThat(String message) => throwsA(
    isA<ServerSignInException>().having((e) => e.message, 'message', message),
  );

  void version(int status, Object? body) =>
      adapter.onGet('$_origin/version', (s) => s.reply(status, body));

  void login(int status, Object? body) => adapter.onPost(
    '$_origin/api/auth/login',
    (s) => s.reply(status, body),
    data: {'password': 'pass', 'deviceName': 'Pixel 9', 'client': 'app'},
  );

  group('check', () {
    test('adds https and drops a closing slash', () async {
      version(200, {'product': 'heliolytics', 'apiVersion': 1});

      for (final typed in [
        'health.example.com',
        ' health.example.com/ ',
        '$_origin/',
      ]) {
        expect(await signIn.check(typed), Uri.parse(_origin));
      }
    });

    test('refuses plain http and an empty address', () async {
      await expectLater(
        signIn.check('http://health.example.com'),
        saysThat('The server URL must use https://.'),
      );
      await expectLater(
        signIn.check('  '),
        throwsA(isA<ServerSignInException>()),
      );
    });

    test('names what is wrong with the server', () async {
      const notOurs = 'No Heliolytics server answers at this address.';
      for (final (status, body, message) in [
        (200, '<html></html>', notOurs),
        (200, {'product': 'other', 'apiVersion': 1}, notOurs),
        (404, {'product': 'heliolytics', 'apiVersion': 1}, notOurs),
        (
          200,
          {'product': 'heliolytics', 'apiVersion': 0},
          'This server is too old for the app. Update your server.',
        ),
        (
          200,
          {'product': 'heliolytics', 'apiVersion': 2},
          'This server is newer than the app. Update the app.',
        ),
      ]) {
        adapter.reset();
        version(status, body);
        await expectLater(signIn.check(_origin), saysThat(message));
      }
    });

    test('says when nothing answers', () async {
      adapter.onGet(
        '$_origin/version',
        (s) => s.throws(
          0,
          DioException.connectionError(
            requestOptions: RequestOptions(),
            reason: 'refused',
          ),
        ),
      );

      await expectLater(
        signIn.check(_origin),
        saysThat('No answer from this address. Check it and your connection.'),
      );
    });
  });

  group('signIn', () {
    test('saves the token and the server ID', () async {
      login(200, {'token': 'hlt_1', 'serverId': 'server-a'});

      await signIn.signIn(Uri.parse(_origin), 'pass');

      expect(server.status.value, ServerStatus.signedIn);
      expect(server.token, 'hlt_1');
      expect(server.account, 'server-a');
    });

    test('a refusal changes nothing and says why', () async {
      for (final (status, code, message) in [
        (401, 'wrong_password', 'Wrong password.'),
        (
          429,
          'rate_limited',
          'Too many tries. Wait a few minutes and try again.',
        ),
        (
          503,
          'not_set_up',
          'This server has no password yet. Run ./heliolytics password on it.',
        ),
        (
          503,
          'server_busy',
          'The server could not sign you in. Try again.',
        ),
      ]) {
        adapter.reset();
        login(status, {
          'error': {'code': code, 'message': ''},
        });
        await expectLater(
          signIn.signIn(Uri.parse(_origin), 'pass'),
          saysThat(message),
        );
        expect(server.status.value, ServerStatus.none);
      }
    });
  });
}
