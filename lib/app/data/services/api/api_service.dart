import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:get/get.dart' hide Response;

import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_endpoint_policy.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/models/api_key.dart';
import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/models/signed_request.dart';
import 'package:heliolytics/app/core/build_config.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';

/// Base class for every service that calls the Heliolytics API: one place for
/// the base URL, request signing, timeouts, error mapping and logging.
class ApiService extends GetxService {
  ApiService(
    this._config, {
    Dio? dio,
    ApiEndpointPolicy? policy,
    RequestSigner? signer,
  }) : _dio = _withSavedCopies(dio ?? _defaultDio()),
       _policy = policy ?? ApiEndpointPolicy.current,
       _signer = signer ?? RequestSigner();

  final ApiConfigStorage _config;
  final Dio _dio;
  final ApiEndpointPolicy _policy;
  final RequestSigner _signer;

  static Dio _defaultDio() => Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
      sendTimeout: const Duration(seconds: 30),
    ),
  )..interceptors.add(AppLogger.instance.httpLogInterceptor);

  /// Adds the saved-copy interceptors of the app-wide [ConnectivityState],
  /// which main.dart registers with the Hive store. They run inside Dio, after
  /// the request was signed and sent, so a saved copy is only ever returned
  /// for a request that could not reach the server.
  static Dio _withSavedCopies(Dio dio) {
    if (Get.isRegistered<ConnectivityState>()) {
      dio.interceptors.addAll(Get.find<ConnectivityState>().interceptors());
    }
    return dio;
  }

  Future<Map<String, dynamic>> getJsonObject(
    String path, {
    Map<String, String>? query,
  }) async {
    if (demo) return _demoGet(path, query);
    final request = await _buildGet(path, query: query);
    final response = await send(request, await requireApiKey());
    return decodeJsonObject(path, response);
  }

  /// The read Test connection sends: today's daily metrics.
  static const String probePath = '/api/daily-metrics';

  /// Sends one signed [probePath] read for IST today to the origin and key in
  /// [config] and returns its round-trip time. It reads and writes no stored
  /// configuration, so Test connection probes the typed values without
  /// replacing a working setup.
  Future<Duration> probe(ApiConfig config) async {
    final request = SignedRequest.get(
      _policy.resolve(
        config.origin,
        probePath,
        query: {'day': dayKeyFor(istToday())},
      ),
    );
    final stopwatch = Stopwatch()..start();
    final response = await send(request, config.key);
    final elapsed = stopwatch.elapsed;
    decodeJsonObject(probePath, response);
    return elapsed;
  }

  Future<SignedRequest> _buildGet(
    String path, {
    Map<String, String>? query,
  }) async {
    final origin = await requireOrigin();
    return SignedRequest.get(_policy.resolve(origin, path, query: query));
  }

  /// A signed write with [method] and its JSON [body], or with no body at all
  /// when [body] is null. PUT, POST and PATCH send their edit as JSON; DELETE
  /// sends none.
  Future<SignedRequest> buildWrite(
    String path, {
    required String method,
    Map<String, dynamic>? body,
  }) async {
    final origin = await requireOrigin();
    return SignedRequest(
      method: method,
      uri: _policy.resolve(origin, path),
      body: body == null ? Uint8List(0) : utf8.encode(jsonEncode(body)),
      contentType: body == null ? '' : 'application/json',
    );
  }

  Future<SignedRequest> buildJsonPut(String path, Map<String, dynamic> body) =>
      buildWrite(path, method: 'PUT', body: body);

  Future<SignedRequest> buildJsonPost(
    String path,
    Map<String, dynamic>? body,
  ) => buildWrite(path, method: 'POST', body: body);

  Future<SignedRequest> buildMultipart(
    String path, {
    required Uint8List body,
    required String contentType,
  }) async {
    final origin = await requireOrigin();
    return SignedRequest(
      method: 'POST',
      uri: _policy.resolve(origin, path),
      body: body,
      contentType: contentType,
    );
  }

  Future<Uri> requireOrigin() async {
    if (demo) return Uri.parse('https://demo.invalid');
    final base = await _config.read(apiBaseUrlStorageKey);
    if (base == null) throw const ApiNotConfigured();
    return _policy.parseOrigin(base);
  }

  /// Origin plus a key fingerprint: the identity prepared bytes were signed
  /// for, or null when the Cloud API is not configured. A different value
  /// means earlier bytes must not be sent.
  Future<String?> destinationIdentity() async {
    final base = await _config.read(apiBaseUrlStorageKey);
    final rawKey = await _config.read(apiKeyStorageKey);
    if (base == null || rawKey == null) return null;
    ApiKey.parse(rawKey);
    final origin = await requireOrigin();
    final keyDigest = sha256.convert(utf8.encode(rawKey.trim())).toString();
    return '$origin\n$keyDigest';
  }

  Future<ApiKey> requireApiKey() async {
    if (demo) return ApiKey.parse('${ApiKey.phoneKid}.${'0' * 64}');
    final raw = await _config.read(apiKeyStorageKey);
    if (raw == null) throw const ApiNotConfigured();
    return ApiKey.parse(raw);
  }

  /// Sends [request] with fresh authorization for its frozen bytes. In demo
  /// mode nothing leaves the phone and every write answers an empty 200.
  Future<Response<dynamic>> send(SignedRequest request, ApiKey key) async {
    if (demo) {
      AppLogger.instance.log('demo: ${request.method} ${request.uri.path}');
      return Response<dynamic>(
        requestOptions: RequestOptions(path: request.uri.path),
        statusCode: 200,
        data: '{}',
      );
    }
    final headers = <String, String>{
      ..._signer.authHeaders(key: key, request: request),
      Headers.contentLengthHeader: '${request.body.length}',
    };
    if (request.contentType.isNotEmpty) {
      headers[Headers.contentTypeHeader] = request.contentType;
    }
    try {
      return await _dio.requestUri<dynamic>(
        request.uri,
        data: request.body.isEmpty ? null : request.body,
        options: Options(
          method: request.method,
          headers: headers,
          followRedirects: false,
          receiveDataWhenStatusError: true,
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
          sendTimeout: const Duration(minutes: 10),
          receiveTimeout: const Duration(minutes: 2),
        ),
      );
    } on DioException catch (error) {
      final response = error.response;
      if (response != null) return response;
      rethrow;
    }
  }

  void _ensureSuccess(String path, Response<dynamic> response) {
    final status = response.statusCode;
    if (status != null && status >= 200 && status < 300) return;
    throw ApiException.forResponse(path: path, response: response);
  }

  Map<String, dynamic> decodeJsonObject(
    String path,
    Response<dynamic> response,
  ) {
    _ensureSuccess(path, response);
    try {
      final raw = response.data is String
          ? jsonDecode(response.data as String)
          : response.data;
      if (raw is! Map) {
        throw const FormatException('Expected a JSON object');
      }
      return Map<String, dynamic>.from(raw);
    } catch (error) {
      throw ApiException.malformed(path: path, cause: error);
    }
  }

  /// Reads a required JSON list under [key], or reports a malformed response.
  List<dynamic> requireList(
    Map<String, dynamic> data,
    String key,
    String path,
  ) {
    final value = data[key];
    if (value is List) return List<dynamic>.from(value);
    throw ApiException.malformed(
      path: path,
      cause: FormatException('Expected "$key" to be a JSON list'),
    );
  }

  /// Runs [parse], keeping API errors and wrapping every other failure as a
  /// malformed response for [path].
  T parseModel<T>(String path, T Function() parse) {
    try {
      return parse();
    } on ApiException {
      rethrow;
    } catch (error) {
      throw ApiException.malformed(path: path, cause: error);
    }
  }

  /// Fixtures for routes the server does not serve yet. Tests replace this.
  FixtureStore fixtures = FixtureStore();

  /// Serves every read from `assets/fixtures/demo/` ([demoMode]). Tests
  /// replace this.
  bool demo = demoMode;

  /// Route and capability fixtures exist only in debug builds and tests.
  /// Tests set this to false to model a release or profile build.
  bool fixturesAllowed = kDebugMode;

  /// Like [getJsonObject], but a route the server has not registered (404 with
  /// no error object) returns the bundled [fixture] instead. Every other
  /// failure is rethrown unchanged. In demo mode a route without demo data
  /// uses the same [fixture].
  Future<Map<String, dynamic>> getJsonObjectOrFixture(
    String path, {
    Map<String, String>? query,
    required String fixture,
  }) => readOrFixture(
    path,
    query: query,
    fixture: fixture,
    read: () => getJsonObject(path, query: query),
  );

  /// The same demo rule for a POST, but a POST never falls back to the
  /// bundled [fixture] outside demo mode: a write must not report a success
  /// the server did not send.
  Future<Map<String, dynamic>> postJsonObjectOrFixture(
    String path, {
    Map<String, dynamic>? body,
    required String fixture,
  }) => readOrFixture(
    path,
    fixture: fixture,
    write: true,
    read: () async {
      final request = await buildJsonPost(path, body);
      return decodeJsonObject(path, await send(request, await requireApiKey()));
    },
  );

  /// The fixture rule every route the server does not serve yet follows: in
  /// demo mode the demo file for [path] is read first, then a 404 without an
  /// error object returns the bundled [fixture]. Every other failure is
  /// rethrown unchanged. Outside demo mode a fixture is only allowed for a
  /// read in a build where [fixturesAllowed] is true, and only for a bare 404
  /// with no structured error object; a [write] never falls back.
  Future<Map<String, dynamic>> readOrFixture(
    String path, {
    Map<String, String>? query,
    required String fixture,
    required Future<Map<String, dynamic>> Function() read,
    bool write = false,
  }) async {
    if (demo) {
      try {
        return await _demoGet(path, query);
      } on FixtureMissingError {
        return fixtures.route(fixture);
      }
    }
    try {
      return await read();
    } on ApiException catch (error) {
      if (error.type == ApiFailureType.notFound &&
          error.code == null &&
          error.message == null &&
          fixturesAllowed &&
          !write) {
        return fixtures.route(fixture);
      }
      rethrow;
    }
  }

  /// The demo file for [path] (`/api/metrics/hr` reads `metrics-hr.json`).
  /// With `from` and `to` in [query], every top-level list keeps only the
  /// items whose `dayKey`, or IST day of `startedAt`, is in that range.
  Future<Map<String, dynamic>> _demoGet(
    String path,
    Map<String, String>? query,
  ) async {
    final data = await fixtures.demo(
      path.replaceFirst(RegExp(r'^/api/'), '').replaceAll('/', '-'),
    );
    final from = query?['from'];
    final to = query?['to'];
    if (from == null || to == null) return data;
    return {
      for (final MapEntry(:key, :value) in data.entries)
        key: value is List
            ? [
                for (final item in value)
                  if (_demoItemInRange(item, from, to)) item,
              ]
            : value,
    };
  }

  static bool _demoItemInRange(Object? item, String from, String to) {
    if (item is! Map) return true;
    final dayKey = item['dayKey'];
    final startedAt = item['startedAt'];
    final String day;
    if (dayKey is String) {
      day = dayKey;
    } else if (startedAt is String) {
      day = dayKeyFor(istWallClock(DateTime.parse(startedAt)));
    } else {
      return true;
    }
    return day.compareTo(from) >= 0 && day.compareTo(to) <= 0;
  }

  Future<Map<String, dynamic>> capabilityFixture(String name) =>
      gatedCapability(fixtures, name, allowed: fixturesAllowed);
}
