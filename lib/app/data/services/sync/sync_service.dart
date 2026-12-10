import 'package:heliolytics/app/data/models/ingest_result.dart';
import 'package:heliolytics/app/data/models/sync_coverage.dart';
import 'package:heliolytics/app/data/models/signed_request.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';
import 'package:heliolytics/app/data/services/sync/cloud_sync_repository.dart';
import 'package:heliolytics/app/data/services/sync/ingest_request_encoder.dart';
import 'package:heliolytics/app/data/services/sync/sync_payload.dart';

class SyncService extends ApiService implements CloudSyncRepository {
  SyncService(super.config, {super.dio, super.policy, super.signer});

  static const String ingestPath = '/api/ingest';

  final IngestRequestEncoder _encoder = IngestRequestEncoder();

  _PreparedUpload? _prepared;

  Future<SyncCoverage> fetchCoverage() async =>
      SyncCoverage.fromJson(await getJsonObject('/api/metrics/coverage'));

  @override
  Future<IngestResult> uploadPayload(SyncPayload payload) async {
    final prepared = await _preparedFor(payload);
    final response = await send(prepared.request, await requireApiKey());
    if (response.statusCode == 200) {
      final data = decodeJsonObject(ingestPath, response);
      final result = IngestResult.fromJson(
        data,
        expectedSessionId: prepared.sessionId,
      );
      _prepared = null;
      return result;
    }
    throw ApiException.forResponse(path: ingestPath, response: response);
  }

  /// Encodes and signs the body once per payload, so a retry resends the same
  /// bytes.
  Future<_PreparedUpload> _preparedFor(SyncPayload payload) async {
    final cached = _prepared;
    if (cached != null && identical(cached.payload, payload)) return cached;
    final encoded = await _encoder.encode(payload);
    final prepared = _PreparedUpload(
      payload: payload,
      sessionId: encoded.sessionId,
      request: await buildMultipart(
        ingestPath,
        body: encoded.body,
        contentType: encoded.contentType,
      ),
    );
    _prepared = prepared;
    return prepared;
  }
}

class _PreparedUpload {
  const _PreparedUpload({
    required this.payload,
    required this.sessionId,
    required this.request,
  });

  final SyncPayload payload;
  final String sessionId;
  final SignedRequest request;
}
