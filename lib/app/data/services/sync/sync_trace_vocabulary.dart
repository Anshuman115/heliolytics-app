import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';

/// The one vocabulary of a sync trace line. [SyncTrace] checks every line it
/// writes against it and the log export validates every line it shares with
/// it, so a token the orchestrator can emit is exportable and a token outside
/// it never leaves the phone.

/// The tag [syncLog] writes and the word every trace line starts with:
/// `sync run=<n> ...`.
const String syncTraceWord = 'sync';

/// The key that opens every trace line, after [syncTraceWord].
const String syncTraceRunKey = 'run';

/// Keys in the order a line carries them. A key outside this list is never
/// valid.
const List<String> syncTraceKeyOrder = [
  'run',
  'phase',
  'event',
  'trigger',
  'link',
  'lease',
  'kind',
  'from',
  'to',
  'bytes',
  'elapsed_ms',
  'part',
  'stored_rows',
  'outcome',
  'reason',
  'receipt',
  'status',
  'unmatched',
  'missing',
  'partial',
  'shared_elapsed',
];

/// The keys a trace line must carry to be a trace line at all.
const List<String> syncTraceRequiredKeys = ['run', 'phase', 'event'];

final Set<String> _keys = syncTraceKeyOrder.toSet();

/// The `event=` values of [SyncTrace].
abstract final class SyncTraceEvent {
  static const String runStart = 'run_start';
  static const String phaseStart = 'phase_start';
  static const String phaseEnd = 'phase_end';
  static const String lease = 'lease';
  static const String kindDone = 'kind_done';
  static const String kindSkipped = 'kind_skipped';
  static const String partReceipt = 'part_receipt';
  static const String runEnd = 'run_end';

  static const Set<String> all = {
    runStart,
    phaseStart,
    phaseEnd,
    lease,
    kindDone,
    kindSkipped,
    partReceipt,
    runEnd,
  };
}

/// The `reason=` values: why a run, a kind or an upload part did not
/// succeed. Fixed tokens, never free text.
abstract final class SyncTraceReason {
  // Strap and radio.
  static const String linkDropped = 'link_dropped';
  static const String bandBusy = 'band_busy';
  static const String settings = 'settings';
  static const String radioOff = 'radio_off';
  static const String permissionMissing = 'permission_missing';
  static const String notPaired = 'not_paired';
  static const String invalidAddress = 'invalid_address';
  static const String keyRejected = 'key_rejected';
  static const String busy = 'busy';
  static const String unreachable = 'unreachable';
  static const String protocol = 'protocol';
  static const String interrupted = 'interrupted';
  static const String cancelled = 'cancelled';

  // Server and network.
  static const String requestRejected = 'request_rejected';
  static const String rateLimited = 'rate_limited';
  static const String serverBusy = 'server_busy';
  static const String clientError = 'client_error';
  static const String serverError = 'server_error';
  static const String unauthorized = 'unauthorized';
  static const String forbidden = 'forbidden';
  static const String notFound = 'not_found';
  static const String conflict = 'conflict';
  static const String redirect = 'redirect';
  static const String unexpectedStatus = 'unexpected_status';
  static const String malformedResponse = 'malformed_response';
  static const String destinationChanged = 'destination_changed';
  static const String sessionMismatch = 'session_mismatch';
  static const String timeout = 'timeout';
  static const String network = 'network';
  static const String coverageUnavailable = 'coverage_unavailable';

  // Run and kind.
  static const String noData = 'no_data';
  static const String encoding = 'encoding';
  static const String localSave = 'local_save';
  static const String held = 'held';
  static const String unexpected = 'unexpected';
  static const String windowSkip = 'window_skip';
  static const String notOffered = 'not_offered';
  static const String moduleVersion = 'module_version';
  static const String timeLimit = 'time_limit';
  static const String fastCharge = 'fast_charge';
  static const String other = 'other';

  static const Set<String> all = {
    linkDropped,
    bandBusy,
    settings,
    radioOff,
    permissionMissing,
    notPaired,
    invalidAddress,
    keyRejected,
    busy,
    unreachable,
    protocol,
    interrupted,
    cancelled,
    requestRejected,
    rateLimited,
    serverBusy,
    clientError,
    serverError,
    unauthorized,
    forbidden,
    notFound,
    conflict,
    redirect,
    unexpectedStatus,
    malformedResponse,
    destinationChanged,
    sessionMismatch,
    timeout,
    network,
    coverageUnavailable,
    noData,
    encoding,
    localSave,
    held,
    unexpected,
    windowSkip,
    notOffered,
    moduleVersion,
    timeLimit,
    fastCharge,
    other,
  };
}

/// The reason a failed band operation is traced with; null is a busy strap.
String syncTraceReasonForBand(BandFailure? failure) => switch (failure) {
  null => SyncTraceReason.busy,
  BandFailure.notPaired => SyncTraceReason.notPaired,
  BandFailure.invalidAddress => SyncTraceReason.invalidAddress,
  BandFailure.bluetoothOff => SyncTraceReason.radioOff,
  BandFailure.permissionMissing => SyncTraceReason.permissionMissing,
  BandFailure.keyRejected => SyncTraceReason.keyRejected,
  BandFailure.workoutRunning => SyncTraceReason.bandBusy,
  BandFailure.unreachable => SyncTraceReason.unreachable,
  BandFailure.protocol => SyncTraceReason.protocol,
  BandFailure.linkLost => SyncTraceReason.linkDropped,
  BandFailure.interrupted => SyncTraceReason.interrupted,
};

/// The reason an upload that the server answered is traced with.
String syncTraceReasonForApi(ApiFailureType type) => switch (type) {
  ApiFailureType.unauthorized => SyncTraceReason.unauthorized,
  ApiFailureType.forbidden => SyncTraceReason.forbidden,
  ApiFailureType.notFound => SyncTraceReason.notFound,
  ApiFailureType.conflict => SyncTraceReason.conflict,
  ApiFailureType.clientError => SyncTraceReason.clientError,
  ApiFailureType.rateLimited => SyncTraceReason.rateLimited,
  ApiFailureType.serverBusy => SyncTraceReason.serverBusy,
  ApiFailureType.serverError => SyncTraceReason.serverError,
  ApiFailureType.redirect => SyncTraceReason.redirect,
  ApiFailureType.unexpectedStatus => SyncTraceReason.unexpectedStatus,
  ApiFailureType.malformedResponse => SyncTraceReason.malformedResponse,
};

/// The reason a failed run is traced with when no path knew better.
String syncTraceReasonForCause(SyncFailureCause cause) => switch (cause) {
  SyncFailureCause.linkDropped => SyncTraceReason.linkDropped,
  SyncFailureCause.bandBusy => SyncTraceReason.bandBusy,
  SyncFailureCause.strapSettings => SyncTraceReason.settings,
  SyncFailureCause.cancelled => SyncTraceReason.cancelled,
  SyncFailureCause.bluetoothOff => SyncTraceReason.radioOff,
  SyncFailureCause.permissionMissing => SyncTraceReason.permissionMissing,
  SyncFailureCause.other => SyncTraceReason.other,
};

/// The lease a strap operation is traced with.
String syncTraceLeaseFor(BandSessionOp op) => switch (op) {
  BandSessionOp.none => 'none',
  BandSessionOp.sync => 'sync',
  BandSessionOp.liveHr => 'live_hr',
  BandSessionOp.motorProof => 'motor_proof',
  BandSessionOp.bandAlerts => 'band_alerts',
  BandSessionOp.strapConfig => 'strap_config',
  BandSessionOp.alarms => 'alarms',
  BandSessionOp.dump => 'dump',
  BandSessionOp.restart => 'restart',
  BandSessionOp.wearCheck => 'wear_check',
};

const Set<String> _phases = {'connecting', 'fetching', 'uploading', 'idle'};

const Set<String> _triggers = {
  'manual',
  'automatic',
  'setup',
  'resend',
  'retry_upload',
};

final Set<String> _links = {
  for (final state in BandLinkState.values) state.name,
};

final Set<String> _leases = {
  for (final op in BandSessionOp.values) syncTraceLeaseFor(op),
};

const Set<String> _outcomes = {
  'complete',
  'empty',
  'rejected',
  'timed_out',
  'incomplete',
  'failed',
  'skipped',
  'accepted',
  'partial',
  'nothing_new',
};

const Set<String> _receipts = {
  'accepted',
  'partial',
  'refused',
  'request_rejected',
  'blocked',
};

final RegExp _run = RegExp(r'^[1-9][0-9]{0,9}$');
final RegExp _count = RegExp(r'^[0-9]{1,12}$');
final RegExp _status = RegExp(r'^[1-5][0-9]{2}$');
final RegExp _kind = RegExp(
  r'^(?:0x[0-9A-Fa-f]{2}|ch[0-9A-Fa-f]{4}_[0-9A-Fa-f]{2})$',
);
final RegExp _isoUtc = RegExp(
  r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?Z$',
);

/// True when [key] is a trace key.
bool isSyncTraceKey(String key) => _keys.contains(key);

/// True when [value] is a legal value for the trace [key]: a fixed token, a
/// bounded number, a UTC time or a strap kind, never free text.
bool isValidSyncTraceValue(String key, String value) {
  switch (key) {
    case 'run':
      return _run.hasMatch(value);
    case 'phase':
      return _phases.contains(value);
    case 'event':
      return SyncTraceEvent.all.contains(value);
    case 'trigger':
      return _triggers.contains(value);
    case 'link':
      return _links.contains(value);
    case 'lease':
      return _leases.contains(value);
    case 'kind':
      return _kind.hasMatch(value);
    case 'from':
    case 'to':
      return _isoUtc.hasMatch(value) && DateTime.tryParse(value) != null;
    case 'bytes':
    case 'elapsed_ms':
    case 'part':
    case 'stored_rows':
    case 'unmatched':
      return _count.hasMatch(value);
    case 'status':
      return _status.hasMatch(value);
    case 'outcome':
      return _outcomes.contains(value);
    case 'reason':
      return SyncTraceReason.all.contains(value);
    case 'receipt':
      return _receipts.contains(value);
    case 'missing':
      final kinds = value.split(',');
      return kinds.isNotEmpty && kinds.every(_kind.hasMatch);
    case 'partial':
    case 'shared_elapsed':
      return value == 'true' || value == 'false';
    default:
      return false;
  }
}
