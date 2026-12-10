import 'dart:typed_data';

import 'package:heliolytics/app/data/models/ingest_result.dart';

/// One prepared upload. [body] and [contentType] are sent exactly as they are
/// on every attempt; only the signature is rebuilt.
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

  /// Origin and key identity the bytes were prepared for.
  final String destination;
}

/// The Cloud API destination changed after the upload was prepared.
class StaleUploadTarget implements Exception {
  const StaleUploadTarget();

  @override
  String toString() => 'The Cloud API destination changed';
}

abstract class CloudSyncRepository {
  /// Origin and key identity this repository sends to, or null when the Cloud
  /// API is not configured.
  Future<String?> destination();

  /// Posts the frozen [request] bytes, signed against the current config.
  Future<IngestResult> uploadPayload(SyncUploadRequest request);
}
