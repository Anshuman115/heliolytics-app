import 'dart:convert';

import 'package:dio/dio.dart';

/// Why an API call failed.
enum ApiFailureType {
  unauthorized,
  forbidden,
  notFound,
  conflict,
  clientError,
  rateLimited,
  serverBusy,
  serverError,
  redirect,
  unexpectedStatus,
  malformedResponse,
}

/// [read]'s value, or [empty] when its route is one this server does not
/// serve yet ([ApiException.isUnservedRoute]). Every other failure is
/// rethrown, so a section the server serves still fails loudly.
Future<T> unlessUnserved<T>(Future<T> Function() read, T empty) async {
  try {
    return await read();
  } on ApiException catch (error) {
    if (error.isUnservedRoute) return empty;
    rethrow;
  }
}

class ApiException implements Exception {
  const ApiException({
    required this.type,
    required this.path,
    this.statusCode,
    this.code,
    this.message,
    this.retryAfter,
    this.cause,
  });

  /// The backend's code for a route it does not serve
  /// (`internal/middleware/response.go`, `CodeNotFound`).
  static const String unservedRouteCode = 'not_found';

  /// The backend's code for a request it stopped waiting for. An upload may
  /// still be saved after it.
  static const String requestTimeoutCode = 'request_timeout';

  /// The server ran out of time for this request; it did not refuse it.
  bool get isRequestTimeout => code == requestTimeoutCode;

  /// A 404 for a route this server does not serve yet: either a bare 404 with
  /// no error object or the backend's `not_found` error. A 404 with any other
  /// error is the route answering that the thing asked for is missing.
  bool get isUnservedRoute =>
      type == ApiFailureType.notFound &&
      ((code == null && message == null) || code == unservedRouteCode);

  factory ApiException.malformed({required String path, Object? cause}) =>
      ApiException(
        type: ApiFailureType.malformedResponse,
        path: path,
        cause: cause,
      );

  factory ApiException.forResponse({
    required String path,
    required Response<dynamic> response,
  }) {
    final statusCode = response.statusCode;
    final type = switch (statusCode) {
      401 => ApiFailureType.unauthorized,
      403 => ApiFailureType.forbidden,
      404 => ApiFailureType.notFound,
      409 => ApiFailureType.conflict,
      429 => ApiFailureType.rateLimited,
      503 => ApiFailureType.serverBusy,
      final int status when status >= 300 && status < 400 =>
        ApiFailureType.redirect,
      final int status when status >= 400 && status < 500 =>
        ApiFailureType.clientError,
      final int status when status >= 500 => ApiFailureType.serverError,
      _ => ApiFailureType.unexpectedStatus,
    };
    final body = _errorBody(response.data);
    return ApiException(
      type: type,
      path: path,
      statusCode: statusCode,
      code: body?.code,
      message: body?.message,
      retryAfter: response.headers.value('retry-after'),
    );
  }

  final ApiFailureType type;
  final String path;
  final int? statusCode;

  /// Server error code such as `session_conflict`, never a raw body.
  final String? code;

  /// Safe server message for display.
  final String? message;
  final String? retryAfter;
  final Object? cause;

  @override
  String toString() {
    final status = statusCode == null ? '' : ', status: $statusCode';
    final codePart = code == null ? '' : ', code: $code';
    final causePart = cause == null ? '' : ', cause: ${cause.runtimeType}';
    return 'ApiException(${type.name}, path: $path$status$codePart$causePart)';
  }
}

class _ErrorBody {
  const _ErrorBody(this.code, this.message);

  final String? code;
  final String? message;
}

_ErrorBody? _errorBody(Object? data) {
  if (data == null) return null;
  Object? raw;
  try {
    raw = data is String ? jsonDecode(data) : data;
  } catch (_) {
    return null;
  }
  if (raw is! Map) return null;
  final error = raw['error'];
  if (error is! Map) return null;
  final code = error['code'];
  final message = error['message'];
  return _ErrorBody(
    code is String ? code : null,
    message is String ? message : null,
  );
}
