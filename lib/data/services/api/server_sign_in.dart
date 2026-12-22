import 'dart:async';

import 'package:dio/dio.dart';

import 'package:heliolytics/data/services/api/api_endpoint_policy.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/server_connection.dart';

/// A sign-in step that did not work, in words for the user.
class ServerSignInException implements Exception {
  const ServerSignInException(this.message);

  final String message;

  @override
  String toString() => 'ServerSignInException: $message';
}

/// Checks a server address and signs this phone in with the owner's password.
class ServerSignIn {
  ServerSignIn(
    this.server, {
    required Future<String?> Function() deviceName,
    Dio? dio,
    ApiEndpointPolicy? policy,
  }) : _deviceName = deviceName,
       _policy = policy ?? ApiEndpointPolicy.current,
       _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 15),
               sendTimeout: const Duration(seconds: 15),
               receiveTimeout: const Duration(seconds: 30),
             ),
           );

  /// The API this app is written for.
  static const int apiVersion = 1;

  final ServerConnection server;
  final Future<String?> Function() _deviceName;
  final Dio _dio;
  final ApiEndpointPolicy _policy;

  /// The origin of [address] once a Heliolytics server answers there.
  Future<Uri> check(String address) async {
    final Uri origin;
    try {
      origin = _policy.parseOrigin(_withScheme(address.trim()));
    } on ApiEndpointException catch (e) {
      throw ServerSignInException(e.message);
    }
    final response = await _send('GET', origin.resolve('/version'));
    final body = response.data;
    if (response.statusCode != 200 ||
        body is! Map ||
        body['product'] != 'heliolytics' ||
        body['apiVersion'] is! int) {
      throw const ServerSignInException(
        'No Heliolytics server answers at this address.',
      );
    }
    final served = body['apiVersion'] as int;
    if (served < apiVersion) {
      throw const ServerSignInException(
        'This server is too old for the app. Update your server.',
      );
    }
    if (served > apiVersion) {
      throw const ServerSignInException(
        'This server is newer than the app. Update the app.',
      );
    }
    return origin;
  }

  Future<void> signIn(Uri origin, String password) async {
    final response = await _send(
      'POST',
      origin.resolve('/api/auth/login'),
      data: {
        'password': password,
        'deviceName': await _deviceName() ?? 'Android phone',
        'client': 'app',
      },
    );
    final body = response.data;
    if (response.statusCode != 200) {
      throw ServerSignInException(_refusal(response));
    }
    if (body is! Map ||
        body['token'] is! String ||
        body['serverId'] is! String) {
      throw const ServerSignInException('The server sent an unexpected reply.');
    }
    final oldOrigin = server.origin;
    final oldToken = server.token;
    await server.signedIn(
      origin: origin,
      serverId: body['serverId'] as String,
      token: body['token'] as String,
    );
    if (oldOrigin != null && oldToken != null) {
      unawaited(_forget(oldOrigin, oldToken));
    }
  }

  /// Ends the sign-in this one replaced, so the server's device list does not
  /// name this phone twice.
  Future<void> _forget(Uri origin, String token) async {
    try {
      await _send('POST', origin.resolve('/api/auth/logout'), token: token);
    } on ServerSignInException {
      // The old server may be gone; its token stays in its device list.
    }
  }

  Future<Response<dynamic>> _send(
    String method,
    Uri uri, {
    Object? data,
    String? token,
  }) async {
    try {
      return await _dio.requestUri<dynamic>(
        uri,
        data: data,
        options: Options(
          method: method,
          headers: {if (token != null) 'Authorization': 'Bearer $token'},
          followRedirects: false,
          validateStatus: (_) => true,
        ),
      );
    } on DioException catch (e) {
      throw ServerSignInException(
        e.type == DioExceptionType.badCertificate
            ? 'The HTTPS certificate of this address is not valid.'
            : 'No answer from this address. Check it and your connection.',
      );
    }
  }

  static String _refusal(Response<dynamic> response) {
    final error = ApiException.forResponse(
      path: '/api/auth/login',
      response: response,
    );
    return switch (error.code) {
      'wrong_password' => 'Wrong password.',
      'rate_limited' => 'Too many tries. Wait a few minutes and try again.',
      'not_set_up' =>
        'This server has no password yet. Run ./heliolytics password on it.',
      _ => 'The server could not sign you in. Try again.',
    };
  }

  static String _withScheme(String address) {
    final url = address.contains('://') ? address : 'https://$address';
    return url.replaceFirst(RegExp(r'/+$'), '');
  }
}
