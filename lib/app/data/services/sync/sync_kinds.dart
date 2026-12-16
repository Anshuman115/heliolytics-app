import 'package:heliolytics/app/data/models/ingest_result.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/services/sync/sync_payload.dart';

/// The sixteen kinds the Sync by kind pages list, in OpenPencil's order. Each kind
/// groups the strap record types and channel jobs the sync fetches for it;
/// a type that feeds two kinds counts in both.
enum SyncKind {
  activity('Activity', ['0x01', '0x58']),
  heartRate('Heart rate', ['0x01', '0x02', '0x4C', '0x55', '0x57']),
  sleep('Sleep', ['0x48', '0x42']),
  hrv('HRV', ['0x49', '0x4E']),
  restingHr('Resting HR', ['0x3A']),
  peakHr('Peak HR', ['0x3D']),
  hrRecovery('HR recovery', ['0x46']),
  bloodOxygen('Blood oxygen', ['0x25', '0x26']),
  breathingInSleep('Breathing in sleep', ['0x39', '0x27', '0x4A']),
  breathingRate('Breathing rate', ['0x38']),
  stress('Stress', ['0x13', '0x12']),
  heartPoints('Heart points', ['0x0D', paiChannelJobPart]),
  skinTemperature('Skin temperature', ['0x2E', '0x30']),
  workouts('Workouts', ['0x05', '0x06', '0x3B']),
  strapStats('Strap stats', ['0x2C']),
  otherData('Other data', ['0x08', '0x0B', '0x11', '0x1E', '0x3F', '0x40']);

  const SyncKind(this.label, this.typeKeys);

  /// The name the pages draw.
  final String label;

  /// Wire keys of the record types and channel job parts in this kind.
  final List<String> typeKeys;
}

/// Where one kind is in the current or last run.
enum SyncKindStatus { waiting, pulling, done, failed }

/// The last sync of one kind.
class SyncKindEntry {
  const SyncKindEntry({
    required this.kind,
    this.status = SyncKindStatus.waiting,
    this.fetchOutcome,
    this.bytes = 0,
    this.rows,
    this.uploadStatus,
    this.rejected = false,
    this.lastGoodAt,
    this.lastCheckedAt,
    this.newestSampleAt,
    this.lastError,
    this.lastErrorAt,
  });

  final SyncKind kind;
  final SyncKindStatus status;

  /// Why the strap fetch of this kind did not complete; null when it did.
  final TypeFetchOutcome? fetchOutcome;

  /// Raw bytes the strap gave for this kind in the last run.
  final int bytes;

  /// Rows the server confirmed for this kind in the last run; null until an
  /// upload answered for it.
  final int? rows;

  /// How the server took the kind: accepted, partial or raw only.
  final IngestStatus? uploadStatus;

  /// The server rejected the kind's bytes structurally (`type_rejected`).
  final bool rejected;

  /// When the kind last synced without a failure.
  final DateTime? lastGoodAt;

  /// When the strap was last asked for this kind, whatever it answered.
  final DateTime? lastCheckedAt;

  /// The newest record time the server reported for this kind.
  final DateTime? newestSampleAt;

  /// Why the kind last failed (a fetch outcome name or `type_rejected`) and
  /// when. Kept after a later success; compare with [lastGoodAt].
  final String? lastError;
  final DateTime? lastErrorAt;

  bool get failed => status == SyncKindStatus.failed;

  SyncKindEntry copyWith({
    SyncKindStatus? status,
    TypeFetchOutcome? fetchOutcome,
    bool clearFetchOutcome = false,
    int? bytes,
    int? rows,
    IngestStatus? uploadStatus,
    bool? rejected,
    DateTime? lastGoodAt,
    DateTime? lastCheckedAt,
    DateTime? newestSampleAt,
    String? lastError,
    DateTime? lastErrorAt,
  }) => SyncKindEntry(
    kind: kind,
    status: status ?? this.status,
    fetchOutcome: clearFetchOutcome
        ? null
        : (fetchOutcome ?? this.fetchOutcome),
    bytes: bytes ?? this.bytes,
    rows: rows ?? this.rows,
    uploadStatus: uploadStatus ?? this.uploadStatus,
    rejected: rejected ?? this.rejected,
    lastGoodAt: lastGoodAt ?? this.lastGoodAt,
    lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
    newestSampleAt: newestSampleAt ?? this.newestSampleAt,
    lastError: lastError ?? this.lastError,
    lastErrorAt: lastErrorAt ?? this.lastErrorAt,
  );
}

/// The last sync per kind, kept on the phone. A new run keeps each kind's
/// clocks (last good, last checked, newest sample, last error) and clears the
/// rest.
class SyncKindsSnapshot {
  const SyncKindsSnapshot(this.entries, {required this.hasRun});

  /// Every kind waiting and no run seen.
  factory SyncKindsSnapshot.initial() => SyncKindsSnapshot([
    for (final kind in SyncKind.values) SyncKindEntry(kind: kind),
  ], hasRun: false);

  /// One entry per [SyncKind], in OpenPencil's order. [entries] holds exactly
  /// [SyncKind.values.length] items.
  final List<SyncKindEntry> entries;

  /// A run has started since the app opened.
  final bool hasRun;

  int get total => entries.length;

  int get doneCount =>
      entries.where((e) => e.status == SyncKindStatus.done).length;

  int get failedCount => entries.where((e) => e.failed).length;

  /// Kinds the run has passed, drawn done or failed.
  int get reachedCount => doneCount + failedCount;

  /// Where the run is in the list: the done kinds, and the one being pulled.
  int get position => doneCount + (current == null ? 0 : 1);

  /// The kind being pulled now, or null.
  SyncKind? get current {
    for (final entry in entries) {
      if (entry.status == SyncKindStatus.pulling) return entry.kind;
    }
    return null;
  }

  /// Any kind has left the waiting state.
  bool get started => entries.any((e) => e.status != SyncKindStatus.waiting);

  /// The failed kinds, in OpenPencil's order.
  List<SyncKindEntry> get failed => [
    for (final entry in entries)
      if (entry.failed) entry,
  ];

  SyncKindEntry entryOf(SyncKind kind) => entries[kind.index];

  /// A new run: every kind waits again, its clocks stay.
  SyncKindsSnapshot begin() => SyncKindsSnapshot([
    for (final e in entries)
      SyncKindEntry(
        kind: e.kind,
        lastGoodAt: e.lastGoodAt,
        lastCheckedAt: e.lastCheckedAt,
        newestSampleAt: e.newestSampleAt,
        lastError: e.lastError,
        lastErrorAt: e.lastErrorAt,
      ),
  ], hasRun: true);

  /// The fetch reached [typeKey]: kinds whose types all come earlier in the
  /// fetch order are done, the kind holding it is pulling, the rest wait.
  SyncKindsSnapshot reached(String typeKey) {
    final at = _rank[typeKey];
    if (at == null) return this;
    return SyncKindsSnapshot([
      for (final e in entries) e.copyWith(status: _statusAt(e.kind, at)),
    ], hasRun: true);
  }

  static SyncKindStatus _statusAt(SyncKind kind, int rank) {
    var first = _rank.length;
    var last = -1;
    for (final key in kind.typeKeys) {
      final r = _rank[key];
      if (r == null) continue;
      if (r < first) first = r;
      if (r > last) last = r;
    }
    if (last < 0) return SyncKindStatus.waiting;
    if (last < rank) return SyncKindStatus.done;
    if (first <= rank) return SyncKindStatus.pulling;
    return SyncKindStatus.waiting;
  }

  /// The fetch finished: each kind is done, or failed with the outcome its
  /// first unfinished type ended on, and was checked at [at]. With nothing to
  /// upload a done kind is good at [at] now; otherwise only the upload makes
  /// it good.
  SyncKindsSnapshot fetched(SyncPayload payload, DateTime at) {
    return SyncKindsSnapshot([
      for (final e in entries) _fetchedEntry(e, payload, at),
    ], hasRun: true);
  }

  static SyncKindEntry _fetchedEntry(
    SyncKindEntry e,
    SyncPayload payload,
    DateTime at,
  ) {
    TypeFetchOutcome? outcome;
    var bytes = 0;
    for (final key in e.kind.typeKeys) {
      outcome ??= payload.incompleteTypes[key];
    }
    for (final entry in payload.catalog.chunked) {
      if (e.kind.typeKeys.contains(entry.code)) bytes += entry.bytes;
    }
    return SyncKindEntry(
      kind: e.kind,
      status: outcome == null ? SyncKindStatus.done : SyncKindStatus.failed,
      fetchOutcome: outcome,
      bytes: bytes,
      lastGoodAt: outcome == null && payload.rawByCode.isEmpty
          ? at
          : e.lastGoodAt,
      lastCheckedAt: at,
      newestSampleAt: e.newestSampleAt,
      lastError: outcome == null ? e.lastError : outcome.name,
      lastErrorAt: outcome == null ? e.lastErrorAt : at,
    );
  }

  /// The server answered for an upload part: rows and status per kind. A
  /// structural rejection fails the kind; any other answer is a good sync.
  SyncKindsSnapshot uploaded(IngestResult result, DateTime at) {
    final rejected = result.rejectedCodes;
    return SyncKindsSnapshot([
      for (final e in entries) _uploadedEntry(e, result, rejected, at),
    ], hasRun: true);
  }

  static SyncKindEntry _uploadedEntry(
    SyncKindEntry e,
    IngestResult result,
    Set<String> rejectedCodes,
    DateTime at,
  ) {
    var rows = 0;
    var seen = false;
    var rejected = false;
    IngestStatus? status;
    DateTime? newest;
    for (final key in e.kind.typeKeys) {
      if (rejectedCodes.contains(key)) rejected = true;
      final type = result.types[key];
      if (type == null) continue;
      seen = true;
      if (!rejectedCodes.contains(key)) {
        rows += type.rows;
        final through = type.dataThrough;
        if (through != null && (newest == null || through.isAfter(newest))) {
          newest = through;
        }
      }
      status = _worse(status, type.status);
    }
    if (!seen && !rejected) {
      // A kind with no bytes has nothing the server could list.
      return e.status == SyncKindStatus.done && e.bytes == 0
          ? e.copyWith(lastGoodAt: at)
          : e;
    }
    final failed = rejected || e.failed;
    // After a restart a kind whose upload was still open is not reached; the
    // server's answer makes it done.
    return e.copyWith(
      status: rejected
          ? SyncKindStatus.failed
          : e.status == SyncKindStatus.waiting
          ? SyncKindStatus.done
          : e.status,
      rows: (e.rows ?? 0) + rows,
      uploadStatus: status,
      rejected: rejected || e.rejected,
      lastGoodAt: failed ? e.lastGoodAt : at,
      newestSampleAt: _later(e.newestSampleAt, newest),
      lastError: rejected ? typeRejectedWarning : null,
      lastErrorAt: rejected ? at : null,
    );
  }

  static DateTime? _later(DateTime? a, DateTime? b) {
    if (a == null) return b;
    if (b == null) return a;
    return b.isAfter(a) ? b : a;
  }

  static IngestStatus? _worse(IngestStatus? a, IngestStatus b) {
    if (a == null) return b;
    if (a == IngestStatus.partial || b == IngestStatus.partial) {
      return IngestStatus.partial;
    }
    if (a == IngestStatus.rawOnly || b == IngestStatus.rawOnly) {
      return IngestStatus.rawOnly;
    }
    return IngestStatus.accepted;
  }

  /// The run stopped before the fetch finished: the kind being pulled failed
  /// with [outcome] (at [at], when given), the rest keep what they had.
  SyncKindsSnapshot interrupted([
    TypeFetchOutcome outcome = TypeFetchOutcome.disconnected,
    DateTime? at,
  ]) {
    return SyncKindsSnapshot([
      for (final e in entries)
        e.status == SyncKindStatus.pulling
            ? e.copyWith(
                status: SyncKindStatus.failed,
                fetchOutcome: outcome,
                lastError: outcome.name,
                lastErrorAt: at,
              )
            : e,
    ], hasRun: true);
  }

  /// Position of each type key in the fetch order. The PAI channel job runs
  /// just before type 0x0D, so it takes its place.
  static final Map<String, int> _rank = {
    for (var i = 0; i < productionRecordTypes.length; i++)
      productionRecordTypes[i].key: i,
    paiChannelJobPart: productionRecordTypes.indexWhere((t) => t.code == 0x0D),
  };
}
