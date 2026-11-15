import 'package:heliolytics/sync/ingest_result.dart';
import 'package:heliolytics/sync/sync_payload.dart';

abstract class CloudSyncRepository {
  Future<IngestResult> uploadPayload(SyncPayload payload);
}
