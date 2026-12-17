import 'package:dio/dio.dart';

import 'package:heliolytics/app/core/errors/protocol_exception.dart';
import 'package:heliolytics/app/data/services/api/api_endpoint_policy.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/models/api_key.dart';

/// What to tell the user about a failure.
class FriendlyError {
  const FriendlyError(this.message);

  final String message;
}

FriendlyError friendlyError(Object error, {bool offline = false}) =>
    friendlyApiError(error, offline: offline) ??
    const FriendlyError('Something went wrong. Try again.');

/// The user message for a Cloud API failure, or null when [error] did not
/// come from the Cloud API. [offline] is true when the caller knows the phone
/// has no network connection: a request that could not connect then says so
/// instead of blaming the server address.
FriendlyError? friendlyApiError(Object error, {bool offline = false}) {
  if (error is ApiException) {
    return switch (error.type) {
      ApiFailureType.unauthorized => const FriendlyError(
        'Unauthorized. The phone API key in this build was refused. Check the '
        'API_KEY in config.json and that this phone\'s clock is correct.',
      ),
      ApiFailureType.forbidden => const FriendlyError(
        'This key cannot write data. Use your phone API key in config.json.',
      ),
      ApiFailureType.notFound => FriendlyError(
        error.message ??
            'API endpoint not found. Check API_URL in config.json.',
      ),
      ApiFailureType.redirect => const FriendlyError(
        'The API endpoint redirected. Check API_URL in config.json.',
      ),
      ApiFailureType.conflict => const FriendlyError(
        'The server already has different data for this session. Fetch a new '
        'session and upload it.',
      ),
      ApiFailureType.rateLimited => FriendlyError(
        'Too many requests. Wait ${error.retryAfter ?? 'a moment'} and retry.',
      ),
      ApiFailureType.serverBusy => FriendlyError(
        'The server is busy. Wait ${error.retryAfter ?? 'a moment'} and retry.',
      ),
      ApiFailureType.clientError => FriendlyError(
        error.message ??
            'The request was rejected (${error.statusCode ?? 'unknown'}).',
      ),
      ApiFailureType.malformedResponse => const FriendlyError(
        'The server returned invalid data. Try again.',
      ),
      ApiFailureType.serverError || ApiFailureType.unexpectedStatus =>
        FriendlyError('Server error (${error.statusCode ?? 'unknown'}).'),
    };
  }
  if (error is ApiEndpointException) {
    return FriendlyError(error.message);
  }
  if (error is ApiKeyFormatException) {
    return FriendlyError(error.message);
  }
  if (error is ProtocolException) {
    return const FriendlyError(
      'The server returned data this app does not understand. '
      'Update the app and try again.',
    );
  }
  if (error is DioException) {
    return FriendlyError(_noResponseMessage(error, offline: offline));
  }
  return null;
}

/// An upload that could not connect while the phone has no network.
const String noInternetMessage =
    'No internet connection. The upload waits and retries.';

/// Every request goes through `ApiService.send`, which turns HTTP status
/// codes into [ApiException], so a [DioException] here means no
/// response arrived.
String _noResponseMessage(DioException error, {required bool offline}) =>
    switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.transformTimeout =>
        'Request timed out. Check your connection.',
      DioExceptionType.connectionError when offline => noInternetMessage,
      DioExceptionType.connectionError => _connectionHint(error),
      DioExceptionType.badCertificate =>
        'SSL certificate error. Use https:// with a valid cert.',
      DioExceptionType.cancel => 'Request cancelled.',
      DioExceptionType.badResponse || DioExceptionType.unknown =>
        'Network error. Check your connection and API_URL in config.json.',
    };

String _connectionHint(DioException error) {
  final detail = (error.message ?? '').toLowerCase();
  if (detail.contains('failed host lookup') || detail.contains('no address')) {
    return "Can't resolve API host. Check API_URL in config.json.";
  }
  return "Can't reach the server. Check your internet connection and API_URL in config.json.";
}
