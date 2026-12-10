import 'package:heliolytics/app/data/models/ingest_result.dart';
import 'package:heliolytics/app/data/services/sync/sync_payload.dart';

abstract class CloudSyncRepository {
  Future<IngestResult> uploadPayload(SyncPayload payload);
}
