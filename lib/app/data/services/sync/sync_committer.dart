import 'package:dio/dio.dart';

import 'package:heliolytics/app/core/errors/protocol_exception.dart';
import 'package:heliolytics/app/core/utils/error_messages.dart';
import 'package:heliolytics/app/data/models/api_key.dart';
import 'package:heliolytics/app/data/models/ingest_result.dart';
import 'package:heliolytics/app/data/services/api/api_endpoint_policy.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/sync/cloud_sync_repository.dart';
import 'package:heliolytics/app/data/services/sync/pending_upload.dart';
import 'package:heliolytics/app/data/services/sync/sync_log.dart';

/// One attempt to send a pending upload.
sealed class UploadAttempt {
  const UploadAttempt();
}

class UploadAccepted extends UploadAttempt {
  const UploadAccepted(this.result);

  final IngestResult result;
}

class UploadRefused extends UploadAttempt {
  const UploadRefused(
    this.error, {
    required this.retryable,
    this.needsSettings = false,
  });

  final Object error;

  /// Whether sending the same bytes again can help.
  final bool retryable;

  /// The fix is in the Cloud API settings.
  final bool needsSettings;
}

/// The server refused the request itself: 422 `invalid_catalog` or a 400
/// malformed multipart. No type in it counts as stored, and the same bytes
/// are never sent again.
class UploadRequestRejected extends UploadAttempt {
  const UploadRequestRejected(this.error);

  final ApiException error;
}

class SyncCommitter {
  SyncCommitter({required this.repository});

  final CloudSyncRepository repository;

  Future<UploadAttempt> commit(PendingUpload pending) async {
    final IngestResult result;
    try {
      result = await repository.uploadPayload(
        SyncUploadRequest(
          sessionId: pending.sessionId,
          body: pending.body,
          contentType: pending.contentType,
          destination: pending.destination,
        ),
      );
    } catch (e) {
      syncLog('✗ cloud upload failed: ${friendlyError(e).message}', error: e);
      if (_requestLevel(e)) return UploadRequestRejected(e as ApiException);
      return UploadRefused(
        e,
        retryable: _retryable(e),
        needsSettings: friendlyApiError(e)?.needsSettings ?? false,
      );
    }
    syncLog('✓ cloud upload done (${_summary(result)})');
    for (final warning in result.warnings) {
      syncLog('• $warning');
    }
    for (final type in result.types.values) {
      for (final warning in type.warnings) {
        syncLog('• ${type.code}: $warning');
      }
    }
    return UploadAccepted(result);
  }

  static bool _requestLevel(Object error) =>
      error is ApiException &&
      error.type == ApiFailureType.clientError &&
      (error.statusCode == 400 || error.statusCode == 422);

  /// A deterministic answer cannot be fixed by sending the same bytes again.
  static bool _retryable(Object error) {
    if (error is StaleUploadTarget) return false;
    if (error is ApiKeyFormatException) return false;
    if (error is ApiEndpointException) return false;
    if (error is DioException) return true;
    if (error is ProtocolException) return true;
    if (error is ApiException) {
      return switch (error.type) {
        ApiFailureType.conflict ||
        ApiFailureType.unauthorized ||
        ApiFailureType.forbidden ||
        ApiFailureType.notConfigured ||
        ApiFailureType.notFound ||
        ApiFailureType.redirect ||
        ApiFailureType.clientError => false,
        ApiFailureType.rateLimited ||
        ApiFailureType.serverBusy ||
        ApiFailureType.serverError ||
        ApiFailureType.unexpectedStatus ||
        ApiFailureType.malformedResponse => true,
      };
    }
    return true;
  }

  String _summary(IngestResult result) {
    final statuses = <String>[];
    for (final type in result.types.values) {
      statuses.add('${type.code} ${type.status.wire}');
    }
    final partial = result.complete ? '' : ', partial';
    final rejected = result.rejectedCodes.isEmpty
        ? ''
        : ', rejected ${result.rejectedCodes.join(' ')}';
    final dropped = result.droppedRows > 0
        ? ', ${result.droppedRows} dropped'
        : '';
    return '${statuses.join(', ')}$partial$rejected$dropped';
  }
}
