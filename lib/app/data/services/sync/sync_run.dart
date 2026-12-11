import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';

/// What the user can do after a run stops.
enum SyncRecovery { none, retryUpload, syncAgain, openSettings }

/// Where a sync run is now. [connecting] and [fetching] use the strap lease;
/// [uploading] runs after the lease is released.
enum SyncPhase { idle, connecting, fetching, uploading }

/// The current run's phase and, once it ends, its result.
class SyncRunSnapshot {
  const SyncRunSnapshot({
    this.phase = SyncPhase.idle,
    this.outcome,
    this.progressPct = 0,
    this.startedAt,
  });

  final SyncPhase phase;
  final SyncRunOutcome? outcome;

  /// How far the run has got, 0 to 100. Fetching is the first 80 points and
  /// uploading the last 20.
  final int progressPct;

  /// When the current run started; null before one starts.
  final DateTime? startedAt;

  bool get isRunning => phase != SyncPhase.idle;
  bool get isUploading => phase == SyncPhase.uploading;
}

/// How long the run still needs, rounded up to whole minutes, or null before
/// the progress is usable (below 5 per cent).
Duration? estimateSyncRemaining({
  required Duration elapsed,
  required int progressPct,
}) {
  if (progressPct < 5) return null;
  if (progressPct >= 100) return Duration.zero;
  final remainingMs =
      elapsed.inMilliseconds * (100 - progressPct) / progressPct;
  final minutes = (remainingMs / Duration.millisecondsPerMinute).ceil();
  return Duration(minutes: minutes);
}

/// One finished run. A transport success alone is never [SyncAccepted].
sealed class SyncRunOutcome {
  const SyncRunOutcome({this.missingTypes = const {}});

  /// Measured types the strap fetch did not complete, by catalog code.
  final Map<String, TypeFetchOutcome> missingTypes;

  /// One line for the user.
  String get message;

  /// True while the fetched bytes are held for a manual upload retry.
  bool get hasPendingUpload => false;

  /// False when the same bytes must not be sent again.
  bool get canRetryUpload => false;

  /// The manual action this outcome needs.
  SyncRecovery get recovery => SyncRecovery.none;
}

/// The server accepted the upload. [partial] covers a server partial answer
/// and any measured type the strap did not complete.
class SyncAccepted extends SyncRunOutcome {
  const SyncAccepted({
    this.partial = false,
    this.partialCodes = const [],
    this.refreshFailed = false,
    super.missingTypes = const {},
  });

  final bool partial;

  /// Types the server reported as partial.
  final List<String> partialCodes;

  /// The upload was accepted but the cached health data was not refreshed.
  final bool refreshFailed;

  @override
  String get message {
    final base = partial ? 'Some data synced' : 'Upload complete';
    return refreshFailed ? '$base. Refresh to see the new data.' : base;
  }
}

/// The strap had nothing new. Nothing was uploaded.
class SyncNothingNew extends SyncRunOutcome {
  const SyncNothingNew();

  @override
  String get message => 'Nothing new to sync';
}

/// The run stopped. [message] is user-facing.
class SyncFailed extends SyncRunOutcome {
  const SyncFailed(
    this.message, {
    this.hasPendingUpload = false,
    this.canRetryUpload = false,
    this.failureType,
    SyncRecovery? recovery,
    super.missingTypes = const {},
  }) : _recovery = recovery;

  @override
  final String message;

  @override
  final bool hasPendingUpload;

  @override
  final bool canRetryUpload;

  /// Why the upload was refused, when the server answered.
  final ApiFailureType? failureType;

  final SyncRecovery? _recovery;

  @override
  SyncRecovery get recovery =>
      _recovery ??
      (canRetryUpload ? SyncRecovery.retryUpload : SyncRecovery.syncAgain);
}
