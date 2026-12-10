import 'package:dio/dio.dart';

import 'package:heliolytics/app/core/errors/protocol_exception.dart';
import 'package:heliolytics/app/data/services/api/api_endpoint_policy.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/models/api_key.dart';

const String cloudApiNotConfiguredMessage =
    'Configure Cloud API in Settings before syncing.';

/// What to tell the user about a failure, and whether the fix is in the
/// Cloud API settings.
class FriendlyError {
  const FriendlyError(this.message, {this.needsSettings = false});

  final String message;
  final bool needsSettings;
}

FriendlyError friendlyError(Object error) =>
    friendlyApiError(error) ??
    const FriendlyError('Something went wrong. Try again.');

/// The user message for a Cloud API failure, or null when [error] did not
/// come from the Cloud API.
FriendlyError? friendlyApiError(Object error) {
  if (error is ApiException) {
    return switch (error.type) {
      ApiFailureType.notConfigured => const FriendlyError(
        cloudApiNotConfiguredMessage,
        needsSettings: true,
      ),
      ApiFailureType.unauthorized => const FriendlyError(
        'Unauthorized. Re-enter the phone API key in Settings, then check '
        'that this phone\'s clock is correct.',
        needsSettings: true,
      ),
      ApiFailureType.forbidden => const FriendlyError(
        'This key cannot write data. Use your phone API key in Settings.',
        needsSettings: true,
      ),
      ApiFailureType.notFound => FriendlyError(
        error.message ??
            'API endpoint not found. Check the server URL in Settings.',
        needsSettings: true,
      ),
      ApiFailureType.redirect => const FriendlyError(
        'The API endpoint redirected. Check the server URL in Settings.',
        needsSettings: true,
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
      ApiFailureType.serverError ||
      ApiFailureType.unexpectedStatus => FriendlyError(
        'Server error (${error.statusCode ?? 'unknown'}).',
      ),
    };
  }
  if (error is ApiEndpointException) {
    return FriendlyError(error.message, needsSettings: true);
  }
  if (error is ApiKeyFormatException) {
    return FriendlyError(error.message, needsSettings: true);
  }
  if (error is ProtocolException) {
    return const FriendlyError(
      'The server returned data this app does not understand. '
      'Update the app and try again.',
    );
  }
  if (error is DioException) return FriendlyError(_noResponseMessage(error));
  return null;
}

/// Every request goes through `ApiService.send`, which turns HTTP status
/// codes into [ApiException], so a [DioException] here means no
/// response arrived.
String _noResponseMessage(DioException error) => switch (error.type) {
  DioExceptionType.connectionTimeout ||
  DioExceptionType.receiveTimeout ||
  DioExceptionType.sendTimeout ||
  DioExceptionType.transformTimeout => 'Request timed out. Check your connection.',
  DioExceptionType.connectionError => _connectionHint(error),
  DioExceptionType.badCertificate =>
    'SSL certificate error. Use https:// with a valid cert.',
  DioExceptionType.cancel => 'Request cancelled.',
  DioExceptionType.badResponse ||
  DioExceptionType.unknown => 'Network error. Check Settings → Cloud API.',
};

String _connectionHint(DioException error) {
  final detail = (error.message ?? '').toLowerCase();
  if (detail.contains('failed host lookup') || detail.contains('no address')) {
    return "Can't resolve API host. Check the URL in Settings → Cloud API.";
  }
  return "Can't reach the server. Check your internet connection and Cloud API settings.";
}
