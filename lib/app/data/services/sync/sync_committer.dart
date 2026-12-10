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
    return UploadAccepted(result);
  }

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
    final dropped = result.droppedRows > 0
        ? ', ${result.droppedRows} dropped'
        : '';
    return '${statuses.join(', ')}$partial$dropped';
  }
}
