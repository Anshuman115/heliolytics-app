import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/sync/sync_kinds.dart';

/// What the user can do after a run stops.
enum SyncRecovery { none, retryUpload, syncAgain }

/// Why a run stopped, when the sync stack knows. [other] covers every stop
/// that has no row of its own.
enum SyncFailureCause {
  /// The strap link dropped during the run.
  linkDropped,

  /// The strap already has a collection or workout running.
  bandBusy,

  /// The strap health settings could not be read or applied.
  strapSettings,

  /// The phone's Bluetooth is off; no strap read was attempted.
  bluetoothOff,

  /// The Nearby devices permission is missing; no strap read was attempted.
  permissionMissing,

  /// An explicit disconnect or a replaced attempt stopped the run.
  cancelled,
  other,
}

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
    this.kind,
    this.kindPosition = 0,
    this.kindTotal = 0,
    this.pages = 0,
    this.bytes = 0,
  });

  final SyncPhase phase;
  final SyncRunOutcome? outcome;

  /// How far the run has got, 0 to 100. Fetching is the first 80 points and
  /// uploading the last 20.
  final int progressPct;

  /// When the current run started; null before one starts.
  final DateTime? startedAt;

  /// The kind the strap fetch is reading now; null outside the fetch.
  final SyncKind? kind;

  /// Where [kind] stands in the list, 1 based, and how many kinds the list has.
  final int kindPosition;
  final int kindTotal;

  /// Confirmed pages and their bytes for [kind] in this run. A page counts
  /// only once the strap accepted it; both never go back within a kind.
  final int pages;
  final int bytes;

  bool get isRunning => phase != SyncPhase.idle;
  bool get isUploading => phase == SyncPhase.uploading;

  /// True for the one snapshot a run ends on: idle, with its result. A run
  /// that fetched has saved the battery and the last fetch time by then, so a
  /// page that reloads on this reads the new values.
  bool get hasEnded => !isRunning && outcome != null;

  /// A copy with the same run facts and another kind's confirmed units. The
  /// run clock and its percentage are kept.
  SyncRunSnapshot withKind({
    required SyncKind kind,
    required int kindPosition,
    required int kindTotal,
    required int pages,
    required int bytes,
  }) => SyncRunSnapshot(
    phase: phase,
    outcome: outcome,
    progressPct: progressPct,
    startedAt: startedAt,
    kind: kind,
    kindPosition: kindPosition,
    kindTotal: kindTotal,
    pages: pages,
    bytes: bytes,
  );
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
    this.rejectedCodes = const [],
    this.storedRows = 0,
    this.refreshFailed = false,
    super.missingTypes = const {},
  });

  final bool partial;

  /// Types the server committed as readable partials. They are never resent.
  final List<String> partialCodes;

  /// Types the server rejected structurally. Each is fetched again on the
  /// next sync under a new session id.
  final List<String> rejectedCodes;

  /// Rows the server confirmed as stored; never a local count.
  final int storedRows;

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
    this.requestRejected = false,
    this.cause = SyncFailureCause.other,
    this.heldBy,
    this.blockedCode,
    this.held = false,
    this.serverNeedsTime = false,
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

  /// The server refused the request itself (422 or 400): none of its types
  /// counts as stored and the same bytes are not sent again.
  final bool requestRejected;

  /// Why the run stopped, for the failure that has its own screen row.
  final SyncFailureCause cause;

  /// The strap operation that held the link, when [cause] is
  /// [SyncFailureCause.bandBusy] because another operation held it.
  final BandSessionOp? heldBy;

  /// Set when the upload is blocked: the server's error code (for example
  /// `session_conflict`) or `destination_changed`. The bytes stay saved and
  /// are never sent again.
  final String? blockedCode;

  /// The upload waits because of the owner's upload choices; nothing failed.
  final bool held;

  /// The server ran out of time for the upload and may still be saving it.
  /// The app sends the same bytes again by itself, and the server answers
  /// with the saved result.
  final bool serverNeedsTime;

  /// The upload waits and goes on by itself or by the owner's choice; nothing
  /// failed.
  bool get isWaiting => held || serverNeedsTime;

  bool get isBlocked => blockedCode != null;

  final SyncRecovery? _recovery;

  @override
  SyncRecovery get recovery =>
      _recovery ??
      (canRetryUpload ? SyncRecovery.retryUpload : SyncRecovery.syncAgain);
}
