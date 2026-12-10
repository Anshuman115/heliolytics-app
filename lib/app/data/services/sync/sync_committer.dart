import 'package:heliolytics/app/core/utils/error_messages.dart';
import 'package:heliolytics/app/data/services/sync/cloud_sync_repository.dart';
import 'package:heliolytics/app/data/models/ingest_result.dart';
import 'package:heliolytics/app/data/services/sync/sync_log.dart';
import 'package:heliolytics/app/data/services/sync/sync_payload.dart';

sealed class UploadOutcome {
  const UploadOutcome();
}

class Uploaded extends UploadOutcome {
  const Uploaded(this.result);

  final IngestResult result;
}

class UploadFailed extends UploadOutcome {
  const UploadFailed(this.error);

  final Object error;

  String get message {
    final api = friendlyApiError(error);
    return api == null
        ? 'Upload failed. Sync again and retry.'
        : 'Cloud upload failed: ${api.message}';
  }
}

class SyncCommitter {
  SyncCommitter({required this.repository, required this.onUploaded});

  final CloudSyncRepository repository;

  /// Runs after the server accepted a payload; a failure here never turns the
  /// accepted upload into a failed one.
  final Future<void> Function() onUploaded;

  Future<UploadOutcome> commit(SyncPayload payload) async {
    final IngestResult result;
    try {
      result = await repository.uploadPayload(payload);
    } catch (e) {
      syncLog('✗ cloud upload failed: ${friendlyError(e).message}', error: e);
      return UploadFailed(e);
    }
    syncLog('✓ cloud upload done (${_summary(result)})');
    for (final warning in result.warnings) {
      syncLog('• $warning');
    }
    try {
      await onUploaded();
    } catch (e) {
      syncLog('• health data refresh failed', error: e);
    }
    return Uploaded(result);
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
