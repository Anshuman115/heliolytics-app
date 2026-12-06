import 'package:dio/dio.dart';

import 'package:heliolytics/api/config/api_config_storage.dart';
import 'package:heliolytics/api/metrics_api_transport.dart';
import 'package:heliolytics/services/api_exception.dart';
import 'package:heliolytics/api/signed_request.dart';
import 'package:heliolytics/sync/cloud_sync_repository.dart';
import 'package:heliolytics/sync/ingest_request_encoder.dart';
import 'package:heliolytics/sync/ingest_result.dart';
import 'package:heliolytics/sync/sync_payload.dart';

class CloudSyncRepositoryImpl implements CloudSyncRepository {
  CloudSyncRepositoryImpl({required ApiConfigStorage config, required Dio dio})
    : _transport = MetricsApiTransport(config, dio: dio);

  static const String ingestPath = '/api/ingest';

  final MetricsApiTransport _transport;
  final IngestRequestEncoder _encoder = IngestRequestEncoder();

  _PreparedUpload? _prepared;

  @override
  Future<IngestResult> uploadPayload(SyncPayload payload) async {
    final prepared = await _preparedFor(payload);
    final response = await _transport.send(
      prepared.request,
      await _transport.requireApiKey(),
    );
    if (response.statusCode == 200) {
      final data = _transport.decodeJsonObject(ingestPath, response);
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
      request: await _transport.buildMultipart(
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
