import 'package:heliolytics/sync/ingest_result.dart';
import 'package:heliolytics/sync/sync_payload.dart';

abstract class CloudSyncRepository {
  /// Uploads one immutable session and returns the typed C2 outcome.
  Future<IngestResult> uploadPayload(SyncPayload payload);
}
