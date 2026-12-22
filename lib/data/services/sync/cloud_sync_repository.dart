import 'dart:typed_data';

import 'package:heliolytics/data/models/ingest_result.dart';

/// One prepared upload. [body] and [contentType] are sent exactly as they are
/// on every attempt.
class SyncUploadRequest {
  const SyncUploadRequest({
    required this.sessionId,
    required this.body,
    required this.contentType,
    required this.destination,
  });

  final String sessionId;
  final Uint8List body;
  final String contentType;

  /// The server the bytes were prepared for.
  final String destination;
}

abstract class CloudSyncRepository {
  /// The server this repository sends to.
  String get destination;

  /// Posts the frozen [request] bytes.
  Future<IngestResult> uploadPayload(SyncUploadRequest request);
}
