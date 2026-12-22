import 'package:heliolytics/data/models/ingest_result.dart';
import 'package:heliolytics/data/models/sync_coverage.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/api_service.dart';
import 'package:heliolytics/data/services/sync/cloud_sync_repository.dart';

class SyncService extends ApiService implements CloudSyncRepository {
  SyncService(super.server, {super.dio, super.policy});

  static const String ingestPath = '/api/ingest';

  /// In demo mode nothing leaves the phone; one stable destination is enough.
  static const String demoDestination = 'demo';

  Future<SyncCoverage> fetchCoverage() async =>
      SyncCoverage.fromJson(await getJsonObject('/api/metrics/coverage'));

  /// The server this service sends to, so a pending upload saved for one is
  /// never sent to another.
  @override
  String get destination => demo ? demoDestination : server.account;

  /// Sends [request] bytes unchanged.
  @override
  Future<IngestResult> uploadPayload(SyncUploadRequest request) async {
    if (demo) {
      // Demo mode answers writes like it answers reads: nothing leaves the
      // phone, and a fetched demo session is not left pending.
      return IngestResult(sessionId: request.sessionId, complete: true);
    }
    final upload = await buildMultipart(
      ingestPath,
      body: request.body,
      contentType: request.contentType,
    );
    final response = await send(upload);
    if (response.statusCode == 200) {
      final data = decodeJsonObject(ingestPath, response);
      return IngestResult.fromJson(data, expectedSessionId: request.sessionId);
    }
    throw ApiException.forResponse(path: ingestPath, response: response);
  }
}
