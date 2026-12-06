import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'package:heliolytics/api/config/api_config_storage.dart';
import 'package:heliolytics/services/api_exception.dart';
import 'package:heliolytics/api/api_endpoint_policy.dart';
import 'package:heliolytics/api/api_key.dart';
import 'package:heliolytics/api/request_signer.dart';
import 'package:heliolytics/api/signed_request.dart';

/// Signs and sends every authenticated request through one code path.
class MetricsApiTransport {
  MetricsApiTransport(
    this._config, {
    required Dio dio,
    ApiEndpointPolicy? policy,
    RequestSigner? signer,
  }) : _dio = dio,
       _policy = policy ?? ApiEndpointPolicy.current,
       _signer = signer ?? RequestSigner();

  final ApiConfigStorage _config;
  final Dio _dio;
  final ApiEndpointPolicy _policy;
  final RequestSigner _signer;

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
}
