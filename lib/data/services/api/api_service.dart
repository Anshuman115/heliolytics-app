import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:get/get.dart' hide Response;

import 'package:heliolytics/data/services/api/api_endpoint_policy.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/models/api_request.dart';
import 'package:heliolytics/core/build_config.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/services/api/fixture_store.dart';
import 'package:heliolytics/data/services/api/read_requests.dart';

/// Base class for every service that calls the Heliolytics API: one place for
/// the server address, sign-in, timeouts, error mapping and logging.
class ApiService extends GetxService {
  ApiService(this.server, {Dio? dio, ApiEndpointPolicy? policy})
    : _dio = _withSavedCopies(dio ?? _defaultDio(), server),
      _policy = policy ?? ApiEndpointPolicy.current;

  /// The server this phone is signed in to, shared by every service.
  final ServerConnection server;
  final Dio _dio;
  final ApiEndpointPolicy _policy;

  static Dio _defaultDio() =>
      Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 30),
            sendTimeout: const Duration(seconds: 30),
          ),
        )
        ..httpClientAdapter = _adapter
        ..interceptors.add(AppLogger.instance.httpLogInterceptor);

  /// One connection pool for every service, kept open for a minute after the
  /// last request. With a pool per service and Dart's 15 seconds, most page
  /// opens paid for new secure connections before reading anything.
  static final IOHttpClientAdapter _adapter = IOHttpClientAdapter(
    createHttpClient: () =>
        HttpClient()..idleTimeout = const Duration(minutes: 1),
  );

  /// Adds the saved-copy interceptors of the app-wide [ConnectivityState],
  /// which main.dart registers with the Hive store. They run inside Dio, after
  /// the request was sent, so a saved copy is only ever returned
  /// for a request that could not reach the server.
  static Dio _withSavedCopies(Dio dio, ServerConnection server) {
    if (Get.isRegistered<ConnectivityState>()) {
      dio.interceptors.addAll(
        Get.find<ConnectivityState>().interceptors(() => server.account),
      );
    }
    return dio;
  }

  /// Whether two callers asking for the same route at the same time share one
  /// request. A service whose reads race by design, where a newer reply must
  /// supersede an older one, turns this off.
  bool get shareReads => true;

  /// Reads [path] once per equivalent request. Two callers asking for the same
  /// account, route and parameters while the first is still in flight share
  /// its reply; the reply is never kept, so the next read asks again.
  ///
  /// The HTTP log never receives a [secret] reply.
  Future<Map<String, dynamic>> getJsonObject(
    String path, {
    Map<String, String>? query,
    bool secret = false,
  }) {
    if (demo) return _demoGet(path, query);
    Future<Map<String, dynamic>> read() async {
      final response = await send(
        _buildGet(path, query: query),
        secret: secret,
      );
      return decodeJsonObject(path, response);
    }

    if (!shareReads) return read();
    return ReadRequests.instance.share(
      account: server.account,
      path: path,
      query: query,
      read: read,
    );
  }

  /// The body of a GET that is not JSON, such as a GPX file.
  Future<String> getText(String path) async {
    final response = await send(_buildGet(path));
    _ensureSuccess(path, response);
    return response.data as String;
  }

  /// Drops the copies on this phone of every GET whose path matches [pattern],
  /// after a write made them wrong.
  Future<void> forgetSavedCopies(String pattern) async {
    if (!Get.isRegistered<ConnectivityState>()) return;
    await Get.find<ConnectivityState>().store.deleteFromPath(RegExp(pattern));
  }

  /// How long an open stream may stay silent. The server sends at least a
  /// comment every 15 seconds.
  static const Duration _streamSilence = Duration(seconds: 25);

  /// The bytes of a GET the server keeps sending until it is done or [cancel]
  /// is cancelled. They are never saved on the phone and never logged.
  Future<Stream<Uint8List>> openStream(String path, CancelToken cancel) async {
    final uri = _resolve(path);
    final token = server.token;
    if (token == null) throw _signedOut(path);
    final response = await _dio.getUri<ResponseBody>(
      uri,
      cancelToken: cancel,
      options: Options(
        headers: {'Authorization': 'Bearer $token'},
        followRedirects: false,
        responseType: ResponseType.stream,
        validateStatus: (_) => true,
        receiveTimeout: _streamSilence,
      ),
    );
    if (response.statusCode == 401) server.expire(token);
    final body = response.data!;
    if (response.statusCode == 200) return body.stream;
    throw ApiException.forResponse(
      path: path,
      response: Response<dynamic>(
        requestOptions: response.requestOptions,
        statusCode: response.statusCode,
        headers: response.headers,
        data: await utf8.decodeStream(body.stream),
      ),
    );
  }

  ApiRequest _buildGet(String path, {Map<String, String>? query}) {
    return ApiRequest.get(_resolve(path, query: query));
  }

  Uri _resolve(String path, {Map<String, String>? query}) {
    final origin = demo ? _demoOrigin : server.origin;
    if (origin == null) throw _signedOut(path);
    return _policy.resolve(origin, path, query: query);
  }

  static final Uri _demoOrigin = Uri.https('demo.invalid');

  static ApiException _signedOut(String path) =>
      ApiException(type: ApiFailureType.unauthorized, path: path);

  /// A write with [method] and its JSON [body], or with no body at all
  /// when [body] is null. PUT, POST and PATCH send their edit as JSON; DELETE
  /// sends none.
  Future<ApiRequest> buildWrite(
    String path, {
    required String method,
    Map<String, dynamic>? body,
  }) async {
    return ApiRequest(
      method: method,
      uri: _resolve(path),
      body: body == null ? Uint8List(0) : utf8.encode(jsonEncode(body)),
      contentType: body == null ? '' : 'application/json',
    );
  }

  Future<ApiRequest> buildJsonPut(String path, Map<String, dynamic> body) =>
      buildWrite(path, method: 'PUT', body: body);

  Future<ApiRequest> buildJsonPost(String path, Map<String, dynamic>? body) =>
      buildWrite(path, method: 'POST', body: body);

  Future<ApiRequest> buildMultipart(
    String path, {
    required Uint8List body,
    required String contentType,
  }) async {
    return ApiRequest(
      method: 'POST',
      uri: _resolve(path),
      body: body,
      contentType: contentType,
    );
  }

  /// Sends [request] with this phone's token. Signed out, it fails as
  /// unauthorized without asking the server. In demo mode nothing leaves the phone and every write answers an empty 200.
  ///
  /// A write the server accepted (any non-GET with a 2xx reply) ends the read
  /// epoch here, the one place every write passes, so a read that started
  /// before it never answers a read that starts after it.
  ///
  /// A [secret] request carries a key or a sign-in code, so the HTTP log never
  /// receives it. [receiveLimit] replaces the usual wait for a reply.
  Future<Response<dynamic>> send(
    ApiRequest request, {
    bool secret = false,
    Duration? receiveLimit,
  }) async {
    final response = await _dispatch(request, secret, receiveLimit);
    final status = response.statusCode;
    if (request.method != 'GET' &&
        status != null &&
        status >= 200 &&
        status < 300) {
      ReadRequests.instance.invalidate();
    }
    return response;
  }

  /// Uploads move large bodies, so they alone may outlast the 30 second limit
  /// a write has.
  static const List<String> _bulkRoutes = ['/api/ingest'];

  /// How long a read waits for a silent server before the saved copy takes
  /// its place. The server answers a read well within a second.
  static const Duration _readLimit = Duration(seconds: 10);

  Future<Response<dynamic>> _dispatch(
    ApiRequest request,
    bool secret,
    Duration? receiveLimit,
  ) async {
    if (demo) {
      AppLogger.instance.log('demo: ${request.method} ${request.uri.path}');
      return Response<dynamic>(
        requestOptions: RequestOptions(path: request.uri.path),
        statusCode: 200,
        data: '{}',
      );
    }
    final token = server.token;
    if (token == null) throw _signedOut(request.uri.path);
    final headers = <String, String>{
      'Authorization': 'Bearer $token',
      Headers.contentLengthHeader: '${request.body.length}',
    };
    if (request.contentType.isNotEmpty) {
      headers[Headers.contentTypeHeader] = request.contentType;
    }
    final bulk = _bulkRoutes.any(request.uri.path.contains);
    try {
      final response = await _dio.requestUri<dynamic>(
        request.uri,
        data: request.body.isEmpty ? null : request.body,
        options: Options(
          method: request.method,
          headers: headers,
          followRedirects: false,
          receiveDataWhenStatusError: true,
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
          sendTimeout: bulk ? const Duration(minutes: 10) : null,
          receiveTimeout:
              receiveLimit ??
              (bulk
                  ? const Duration(minutes: 2)
                  : (request.method == 'GET' ? _readLimit : null)),
          extra: secret ? const {secretRequestExtra: true} : null,
        ),
      );
      if (response.statusCode == 401) server.expire(token);
      return response;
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
      throw _unreadable(path, error);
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
      throw _unreadable(path, error);
    }
  }

  /// Logged here, since pages show the same words for every failed read.
  ApiException _unreadable(String path, Object cause) {
    // A FormatException quotes the reply, which may hold coordinates.
    AppLogger.instance.log(
      'Unreadable reply from $path',
      error: cause is FormatException ? cause.message : cause,
    );
    return ApiException.malformed(path: path, cause: cause);
  }

  /// Demo data and capability fixtures. Tests replace this.
  FixtureStore fixtures = FixtureStore();

  /// Serves every read from `assets/fixtures/demo/` ([demoMode]). Tests
  /// replace this.
  bool demo = demoMode;

  /// Capability fixtures exist only in debug builds and tests.
  /// Tests set this to false to model a release or profile build.
  bool fixturesAllowed = debugBuild;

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
