import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/ingest_result.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/sync/cloud_sync_repository.dart';
import 'package:heliolytics/app/data/services/sync/pending_upload.dart';
import 'package:heliolytics/app/data/services/sync/sync_committer.dart';

class _Repository implements CloudSyncRepository {
  _Repository(this.reply);

  final Future<IngestResult> Function() reply;

  @override
  Future<String?> destination() async => 'dest';

  @override
  Future<IngestResult> uploadPayload(SyncUploadRequest request) => reply();
}

final _pending = PendingUpload(
  sessionId: 'sess-1',
  body: Uint8List.fromList([1, 2, 3]),
  contentType: 'multipart/form-data; boundary=b',
  destination: 'dest',
  deviceMac: 'AA:BB:CC:DD:EE:FF',
);

ApiException _status(int status, ApiFailureType type, [String? code]) =>
    ApiException(
      type: type,
      path: '/api/ingest',
      statusCode: status,
      code: code,
    );

Future<UploadAttempt> _commit(Object error) =>
    SyncCommitter(repository: _Repository(() async => throw error)).commit(_pending);

void main() {
  test('422 invalid_catalog is a request-level rejection', () async {
    final attempt = await _commit(
      _status(422, ApiFailureType.clientError, 'invalid_catalog'),
    );

    expect(attempt, isA<UploadRequestRejected>());
    expect((attempt as UploadRequestRejected).error.code, 'invalid_catalog');
  });

  test('400 malformed multipart is a request-level rejection', () async {
    final attempt = await _commit(
      _status(400, ApiFailureType.clientError, 'malformed_multipart'),
    );

    expect(attempt, isA<UploadRequestRejected>());
  });

  test('other refusals keep their own meaning', () async {
    final conflict = await _commit(
      _status(409, ApiFailureType.conflict, 'session_conflict'),
    );
    final forbidden = await _commit(_status(403, ApiFailureType.forbidden));
    final busy = await _commit(_status(503, ApiFailureType.serverBusy));
    final other4xx = await _commit(_status(413, ApiFailureType.clientError));

    expect(conflict, isA<UploadRefused>());
    expect((conflict as UploadRefused).retryable, isFalse);
    expect((forbidden as UploadRefused).needsSettings, isTrue);
    expect((busy as UploadRefused).retryable, isTrue);
    expect(other4xx, isA<UploadRefused>());
    expect((other4xx as UploadRefused).retryable, isFalse);
  });

  test('an accepted reply is returned as it was read', () async {
    const result = IngestResult(sessionId: 'sess-1', complete: true);

    final attempt = await SyncCommitter(
      repository: _Repository(() async => result),
    ).commit(_pending);

    expect((attempt as UploadAccepted).result, same(result));
  });
}
