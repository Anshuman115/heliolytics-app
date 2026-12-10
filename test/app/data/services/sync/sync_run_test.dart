import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';

void main() {
  group('run outcome messages', () {
    test('a complete upload says so', () {
      expect(const SyncAccepted().message, 'Upload complete');
      expect(const SyncAccepted().partial, isFalse);
    });

    test('an accepted partial asks for no resend', () {
      const outcome = SyncAccepted(
        partial: true,
        partialCodes: ['0x01'],
        missingTypes: {'0x13': TypeFetchOutcome.timedOut},
      );

      expect(outcome.message, 'Some data synced');
      expect(outcome.canRetryUpload, isFalse);
      expect(outcome.hasPendingUpload, isFalse);
      expect(outcome.recovery, SyncRecovery.none);
      expect(outcome.partialCodes, ['0x01']);
      expect(outcome.missingTypes['0x13'], TypeFetchOutcome.timedOut);
    });

    test('a refresh failure says the data needs a refresh', () {
      expect(
        const SyncAccepted(refreshFailed: true).message,
        'Upload complete. Refresh to see the new data.',
      );
      expect(
        const SyncAccepted(partial: true, refreshFailed: true).message,
        'Some data synced. Refresh to see the new data.',
      );
    });

    test('nothing new says so', () {
      expect(const SyncNothingNew().message, 'Nothing new to sync');
    });

    test('a failure carries its pending and retry flags', () {
      const retryable = SyncFailed(
        'Upload failed. Retry the upload.',
        hasPendingUpload: true,
        canRetryUpload: true,
        missingTypes: {'0x01': TypeFetchOutcome.badPage},
      );
      const refused = SyncFailed('Cloud API settings changed. Sync again.');

      expect(retryable.message, 'Upload failed. Retry the upload.');
      expect(retryable.hasPendingUpload, isTrue);
      expect(retryable.canRetryUpload, isTrue);
      expect(retryable.recovery, SyncRecovery.retryUpload);
      expect(retryable.missingTypes['0x01'], TypeFetchOutcome.badPage);
      expect(refused.hasPendingUpload, isFalse);
      expect(refused.canRetryUpload, isFalse);
      expect(refused.recovery, SyncRecovery.syncAgain);
    });
  });

  group('run snapshot', () {
    test('an upload is running but not the strap part', () {
      const snapshot = SyncRunSnapshot(phase: SyncPhase.uploading);

      expect(snapshot.isRunning, isTrue);
      expect(snapshot.isUploading, isTrue);
      expect(snapshot.outcome, isNull);
    });

    test('an idle snapshot keeps the last outcome', () {
      const outcome = SyncNothingNew();
      const snapshot = SyncRunSnapshot(outcome: outcome);

      expect(snapshot.isRunning, isFalse);
      expect(snapshot.isUploading, isFalse);
      expect(snapshot.outcome, same(outcome));
    });
  });
}
