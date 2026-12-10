import 'package:heliolytics/app/data/models/ingest_result.dart';
import 'package:heliolytics/app/data/models/sync_coverage.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';
import 'package:heliolytics/app/data/services/sync/cloud_sync_repository.dart';

class SyncService extends ApiService implements CloudSyncRepository {
  SyncService(super.config, {super.dio, super.policy, super.signer});

  static const String ingestPath = '/api/ingest';

  /// In demo mode nothing leaves the phone; one stable destination is enough.
  static const String demoDestination = 'demo';

  Future<SyncCoverage> fetchCoverage() async =>
      SyncCoverage.fromJson(await getJsonObject('/api/metrics/coverage'));

  /// The origin and key fingerprint this service sends to, so a pending
  /// upload cannot be sent after the configuration changed.
  @override
  Future<String?> destination() async {
    if (demo) return demoDestination;
    return destinationIdentity();
  }

  /// Sends [request] bytes unchanged, signed against the current config.
  @override
  Future<IngestResult> uploadPayload(SyncUploadRequest request) async {
    final current = await destination();
    if (current == null) throw const ApiNotConfigured();
    if (current != request.destination) throw const StaleUploadTarget();
    if (demo) {
      // Demo mode answers writes like it answers reads: nothing leaves the
      // phone, and a fetched demo session is not left pending.
      return IngestResult(sessionId: request.sessionId, complete: true);
    }
    final signed = await buildMultipart(
      ingestPath,
      body: request.body,
      contentType: request.contentType,
    );
    final response = await send(signed, await requireApiKey());
    if (response.statusCode == 200) {
      final data = decodeJsonObject(ingestPath, response);
      return IngestResult.fromJson(
        data,
        expectedSessionId: request.sessionId,
      );
    }
    throw ApiException.forResponse(path: ingestPath, response: response);
  }
}
