import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:get/get.dart' show GetxService;

import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_endpoint_policy.dart';
import 'package:heliolytics/app/data/models/api_key.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/request_signer.dart';
import 'package:heliolytics/app/data/models/signed_request.dart';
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
  }) : _dio = dio ?? _defaultDio(),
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

  Future<Map<String, dynamic>> getJsonObject(
    String path, {
    Map<String, String>? query,
  }) async {
    final request = await _buildGet(path, query: query);
    final response = await send(request, await requireApiKey());
    return decodeJsonObject(path, response);
  }

  Future<SignedRequest> _buildGet(
    String path, {
    Map<String, String>? query,
  }) async {
    final origin = await requireOrigin();
    return SignedRequest.get(_policy.resolve(origin, path, query: query));
  }

  Future<SignedRequest> buildJsonPut(
    String path,
    Map<String, dynamic> body,
  ) async {
    final origin = await requireOrigin();
    return SignedRequest.json(
      _policy.resolve(origin, path),
      utf8.encode(jsonEncode(body)),
    );
  }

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
    final base = await _config.read(apiBaseUrlStorageKey);
    if (base == null) throw const ApiNotConfigured();
    return _policy.parseOrigin(base);
  }

  Future<ApiKey> requireApiKey() async {
    final raw = await _config.read(apiKeyStorageKey);
    if (raw == null) throw const ApiNotConfigured();
    return ApiKey.parse(raw);
  }

  /// Sends [request] with fresh authorization for its frozen bytes.
  Future<Response<dynamic>> send(SignedRequest request, ApiKey key) async {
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
  List<dynamic> requireList(Map<String, dynamic> data, String key, String path) {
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

  /// Like [getJsonObject], but a route the server has not registered (404 with
  /// no error body) returns the bundled [fixture] instead. Every other failure
  /// is rethrown unchanged.
  Future<Map<String, dynamic>> getJsonObjectOrFixture(
    String path, {
    Map<String, String>? query,
    required String fixture,
  }) async {
    try {
      return await getJsonObject(path, query: query);
    } on ApiException catch (error) {
      if (error.type == ApiFailureType.notFound && error.code == null) {
        return fixtures.route(fixture);
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>> capabilityFixture(String name) =>
      fixtures.capability(name);
}
